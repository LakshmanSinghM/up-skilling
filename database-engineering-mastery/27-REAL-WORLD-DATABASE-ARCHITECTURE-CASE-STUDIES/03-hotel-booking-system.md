# Case Study 03: High-Concurrency Airline / Cinema Booking & Seat Inventory System

## 1. Requirements & Traffic Profile
- **Scenario:** Flash-sale concert ticket release or airline seat selection—50,000 concurrent users competing for 500 seats (`100:1` contention ratio).
- **SLA:** Zero double-booking; temporary 10-minute seat hold while user enters payment details; automatic release of expired holds.

## 2. Database Schema & State Machine (PostgreSQL 16+)

```sql
CREATE TABLE event_seats (
    event_id      BIGINT NOT NULL,
    seat_number   VARCHAR(16) NOT NULL,
    status        VARCHAR(16) NOT NULL CHECK (status IN ('AVAILABLE', 'HELD', 'BOOKED')),
    held_by_user  BIGINT,
    hold_expires_at TIMESTAMPTZ,
    booking_id    UUID,
    version       INT NOT NULL DEFAULT 0,
    PRIMARY KEY (event_id, seat_number)
);

-- Partial index accelerates background sweep of expired holds without scanning booked seats
CREATE INDEX idx_expired_seat_holds
    ON event_seats (hold_expires_at)
    WHERE status = 'HELD';
```

## 3. Concurrency Control: `SKIP LOCKED` + Optimistic Hold Transitions

### Finding Available Seats Without Lock Pile-Ups (`FOR UPDATE SKIP LOCKED`)
When users ask for "any 2 adjacent available seats", standard `SELECT ... FOR UPDATE` forces 1,000 buyers to queue behind Seat A1. `SKIP LOCKED` lets PostgreSQL skip locked rows and immediately hand each buyer a different available seat:

```sql
-- Atomically claim up to 2 available seats without blocking concurrent buyers
WITH claimed AS (
    SELECT event_id, seat_number
    FROM event_seats
    WHERE event_id = :eventId
      AND status = 'AVAILABLE'
    ORDER BY seat_number
    LIMIT 2
    FOR UPDATE SKIP LOCKED
)
UPDATE event_seats s
SET status = 'HELD',
    held_by_user = :userId,
    hold_expires_at = NOW() + INTERVAL '10 minutes',
    version = version + 1
FROM claimed
WHERE s.event_id = claimed.event_id
  AND s.seat_number = claimed.seat_number
RETURNING s.seat_number, s.hold_expires_at;
```

### Confirming a Specific Seat Selection (Zero Double-Booking)
```sql
-- Confirming user-chosen seat A12 -> only succeeds if still AVAILABLE or expired HELD
UPDATE event_seats
SET status = 'HELD',
    held_by_user = :userId,
    hold_expires_at = NOW() + INTERVAL '10 minutes',
    version = version + 1
WHERE event_id = :eventId
  AND seat_number = :seatNumber
  AND (
      status = 'AVAILABLE'
      OR (status = 'HELD' AND hold_expires_at < NOW())
  )
RETURNING version;
```

### Confirming Payment (HELD -> BOOKED)
```sql
UPDATE event_seats
SET status = 'BOOKED',
    booking_id = :bookingId,
    hold_expires_at = NULL,
    version = version + 1
WHERE event_id = :eventId
  AND seat_number = :seatNumber
  AND status = 'HELD'
  AND held_by_user = :userId
  AND hold_expires_at >= NOW();
```

## 4. Scaling Front-Door Reads with Redis
During a flash sale, 99% of traffic is users refreshing the seat map (`GET /events/99/seats`):
- Cache the seat-map status bitmap/JSON in **Redis** with a 1–2s TTL or event-driven updates via Kafka/Debezium.
- Optionally put a Redis **waiting room / rate limiter** in front of checkout so PostgreSQL only sees legitimate seat-hold mutations, not page-refresh storms.
- Run a lightweight background worker every 30s (`UPDATE event_seats SET status='AVAILABLE', held_by_user=NULL WHERE status='HELD' AND hold_expires_at < NOW()`) using the partial index `idx_expired_seat_holds`.
