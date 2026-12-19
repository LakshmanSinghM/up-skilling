# Module 21: Redis Caching & Data Distribution

## 1. Learning Objectives
- Understand Redis's single-threaded event-loop architecture and core data structures.
- Implement Cache-Aside, Read-Through, Write-Through, and Write-Behind caching strategies in Spring Boot.
- Diagnose and defend against Cache Stampede, Cache Penetration, Cache Avalanche, and Hot Keys.
- Solve dual-write database/cache consistency dilemmas using TTLs, versioning, and CDC invalidation.

## 2. Prerequisites
- Module 11 (Database Performance & Optimization), Module 16 (Database Scalability Fundamentals).
- Basic Spring Boot and Redis 7.2 Docker environment (`implementations/docker/docker-compose.yml`).

## 3. Beginner Explanation
A relational database stores data safely on disk with full ACID guarantees, which takes milliseconds per query. Redis stores data in RAM with an in-memory hash table, responding in sub-milliseconds. Putting Redis in front of PostgreSQL or MySQL lets the application serve 80–95% of repeated read traffic from memory without touching disk.

## 4. Technical Explanation & Internal Working
Redis 7.2 processes commands sequentially on a single main event-loop thread using OS I/O multiplexing (`epoll` on Linux, `kqueue` on macOS), avoiding lock contention between worker threads on data structures. Network I/O (socket reads/writes) can optionally be offloaded to I/O threads (`io-threads`), while command execution remains atomic.

```mermaid
flowchart LR
    App["Spring Boot Service"] -->|"1. GET product:42"| Redis["Redis 7.2 (RAM)"]
    Redis -->|"2a. Cache HIT (<1ms)"| App
    Redis -.->|"2b. Cache MISS"| App
    App -->|"3. SELECT * FROM products WHERE id=42"| DB["PostgreSQL / MySQL"]
    DB -->|"4. Row Result"| App
    App -->|"5. SETEX product:42 300 {json}"| Redis
```

## 5. Caching Patterns Compared

| Pattern | Read Path | Write Path | Consistency Risk | Best For |
|---------|-----------|------------|------------------|----------|
| **Cache-Aside** | App checks Redis; on miss queries DB & populates Redis | App writes DB, then **deletes** (invalidates) Redis key | Low (brief stale window during concurrent read/write) | Most REST APIs & microservices |
| **Read-Through** | Cache provider loads from DB transparently on miss | Same as Cache-Aside or Write-Through | Low | Libraries like Caffeine/Guava or RedisGears |
| **Write-Through** | Reads from cache | App writes cache; cache synchronously writes DB | Very Low (always synced) | Financial/session state needing read-after-write |
| **Write-Behind** | Reads from cache | App writes cache; cache flushes asynchronously to DB in batches | **High** (data loss if Redis crashes before flush) | High-write analytics, view counters, leaderboards |

## 6. Cache Failure Modes & Production Defenses

### 6.1 Cache Stampede (Dog-Piling)
- **Failure:** A popular key expires under 10,000 QPS; thousands of threads simultaneously miss the cache and slam PostgreSQL with identical queries.
- **Defenses:**
  1. **Singleflight / Distributed Mutex:** Only one thread acquires a lock (`SET lock:product:42 1 NX PX 3000`) to rebuild from DB; others wait briefly or retry.
  2. **Probabilistic Early Expiration (PER):** Recompute slightly before TTL expires based on compute time and remaining TTL.
  3. **Background Refresh:** Refresh hot keys asynchronously via a scheduler before expiry.

### 6.2 Cache Penetration
- **Failure:** Attackers or buggy clients request non-existent IDs (`id = -1`, random UUIDs). Neither Redis nor DB has them, so every request hits the DB.
- **Defenses:**
  1. **Cache Null Markers:** Store a sentinel (`"__NULL__"`) with a short TTL (e.g., 30–60s).
  2. **Bloom Filter:** Maintain a compact bitset in Redis (`RedisBloom` or Guava) checking existence before querying DB.

### 6.3 Cache Avalanche
- **Failure:** 500,000 keys were warmed at midnight with the exact same `TTL = 3600s`. At 01:00 AM all expire simultaneously, collapsing the database.
- **Defense:** **Jittered TTL** — `ttl = baseTtl + ThreadLocalRandom.current().nextInt(0, 300)`.

### 6.4 Hot Key Saturation
- **Failure:** One viral item (`product:999`) receives 80% of cluster traffic, saturating the single Redis shard holding that hash slot and its network interface.
- **Defense:** **Two-Level (L1 + L2) Caching** — keep a tiny, short-TTL (5–15s) in-process **Caffeine** L1 cache in each Spring Boot JVM in front of Redis L2.

## 7. Java / Spring Boot Implementation (Java 17 + Spring Boot 3.x)

```java
package com.example.db.cache;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.Optional;
import java.util.concurrent.ThreadLocalRandom;

@Service
public class ProductCacheService {

    private static final String NULL_MARKER = "__NULL__";
    private final StringRedisTemplate redis;
    private final ProductRepository repository;
    private final ObjectMapper mapper;

    public ProductCacheService(StringRedisTemplate redis,
                               ProductRepository repository,
                               ObjectMapper mapper) {
        this.redis = redis;
        this.repository = repository;
        this.mapper = mapper;
    }

    public Optional<ProductDto> getProduct(Long id) {
        String key = "product:" + id;
        String cached = redis.opsForValue().get(key);

        if (NULL_MARKER.equals(cached)) {
            return Optional.empty(); // Penetration defense
        }
        if (cached != null) {
            return Optional.of(deserialize(cached));
        }

        // Stampede defense: distributed lock with NX + expiry
        String lockKey = "lock:" + key;
        Boolean acquired = redis.opsForValue().setIfAbsent(lockKey, "1", Duration.ofSeconds(3));
        if (Boolean.TRUE.equals(acquired)) {
            try {
                Optional<ProductDto> fromDb = repository.findDtoById(id);
                if (fromDb.isEmpty()) {
                    redis.opsForValue().set(key, NULL_MARKER, Duration.ofSeconds(45));
                    return Optional.empty();
                }
                long jitterSeconds = ThreadLocalRandom.current().nextLong(30, 120);
                redis.opsForValue().set(key, serialize(fromDb.get()), Duration.ofMinutes(10).plusSeconds(jitterSeconds));
                return fromDb;
            } finally {
                redis.delete(lockKey);
            }
        } else {
            // Brief backoff retry while peer rebuilds cache
            try { Thread.sleep(40); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
            String retried = redis.opsForValue().get(key);
            return (retried != null && !NULL_MARKER.equals(retried)) ? Optional.of(deserialize(retried)) : repository.findDtoById(id);
        }
    }

    // Write path: Update DB first, then DELETE cache (never update cache first)
    public void updatePrice(Long id, long priceCents) {
        repository.updatePrice(id, priceCents);
        redis.delete("product:" + id);
    }

    private String serialize(ProductDto dto) { /* ObjectMapper writeValueAsString */ return ""; }
    private ProductDto deserialize(String json) { /* ObjectMapper readValue */ return null; }
}
```

## 8. Database / Cache Consistency (Why Delete Beats Update)
Suppose Thread A updates DB (`price = 20`), Thread B updates DB (`price = 30`). If both update Redis (`SET`), network reordering can leave Redis at `20` while DB is `30`. Deleting the cache key after DB commit (`DELETE`) ensures the next reader fetches the committed truth. For strict guarantees under high concurrency, pair **Debezium CDC** (Module 22) to trigger asynchronous cache invalidations directly from the WAL/binlog.

## 9. Common Mistakes & Best Practices
- **Mistake:** Using `KEYS *` in production (blocks the single Redis thread). **Best practice:** Always use `SCAN` with `COUNT`.
- **Mistake:** Putting `@Cacheable` on methods without configuring a TTL (`timeToLive`), causing unbounded eviction churn.
- **Best practice:** Always configure `maxmemory-policy allkeys-lru` or `volatile-lru` and monitor `keyspace_hits / (keyspace_hits + keyspace_misses)` hit ratio (target > 90%).

## 10. Interview Questions & Exercises
1. **Q:** Why do we delete the cache key on update instead of updating it directly?  
   **A:** Concurrent updates can interleave (`DB1 -> DB2 -> Cache2 -> Cache1`), leaving stale values permanently until TTL expiration. Deletion is idempotent and forces a fresh DB read.
2. **Q:** How do you keep a local Caffeine L1 cache synchronized across 10 Spring Boot pods?  
   **A:** Use Redis Pub/Sub or Kafka invalidation events: when a pod mutates an entity, it publishes an eviction message so all pods invalidate their local Caffeine key.
3. **Exercise:** Spin up `redis` via `docker compose up -d redis` and inspect hit/miss stats using `redis-cli INFO stats`.
