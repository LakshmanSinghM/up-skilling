# Chapter 0: System Design Fundamentals (30 Core Concepts)

A complete, example-driven guide to the **30 foundational building blocks of modern System Design**, taking you from how a single HTTP request travels across the internet to scaling distributed databases, caches, queues, and microservices.

> **Source Reference:** Structured around the 30-concept System Design roadmap, enriched with concrete production examples (E-Commerce, LinkedIn, WhatsApp, Instagram, YouTube) and Java / Spring Boot / PostgreSQL / Redis / Kafka engineering context.

---

## Roadmap Overview (30 Concepts in 3 Groups)

| Group 1: Networking, Web & Data Basics (1–10) | Group 2: Scaling & Database Architecture (11–20) | Group 3: Distributed Systems & Reliability (21–30) |
|---|---|---|
| 1. Client-Server Architecture | 11. SQL vs NoSQL | 21. CAP Theorem |
| 2. IP Address | 12. Vertical Scaling | 22. Blob Storage |
| 3. DNS | 13. Horizontal Scaling | 23. CDN |
| 4. Proxy / Reverse Proxy | 14. Load Balancers | 24. WebSockets |
| 5. Latency | 15. Database Indexing | 25. Webhooks |
| 6. HTTP / HTTPS | 16. Replication | 26. Microservices |
| 7. APIs | 17. Sharding | 27. Message Queues |
| 8. REST API | 18. Vertical Partitioning | 28. Rate Limiting |
| 9. GraphQL | 19. Caching | 29. API Gateways |
| 10. Databases | 20. Denormalization | 30. Idempotency |

---

## Part 1: Networking, Web & Data Basics (1–10)

### 1. Client-Server Architecture
- **What it is:** A computing model where **Clients** (browsers, mobile apps, CLI tools, or another backend service) request data or actions, and **Servers** (Spring Boot APIs, Nginx, PostgreSQL) listen, process business logic, and return responses over a network.
- **Why it matters:** Separates presentation (UI) from centralized data storage, security validation, and business rules.
- **Example:** When you open Instagram on your phone (Client), the app sends a request over HTTPS to Instagram's backend servers (`api.instagram.com`), which query databases/caches and return your JSON feed. The phone never connects directly to PostgreSQL.

```mermaid
flowchart LR
    Client["Client (Browser / Mobile App)"] -->|"1. Request (GET /feed)"| Server["Backend Server (Spring Boot)"]
    Server -->|"2. Query Data"| DB[("Database / Cache")]
    DB -->|"3. Rows"| Server
    Server -->|"4. JSON Response (200 OK)"| Client
```

---

### 2. IP Address
- **What it is:** A unique numerical label assigned to every device on a network so packets know *where* to go and *where* to return (`IPv4`: `192.168.1.10`, 32-bit; `IPv6`: `2001:0db8::1`, 128-bit).
- **Public vs Private IP:**
  - **Public IP:** Routable on the public internet (e.g., your AWS Load Balancer IP `52.94.236.248`).
  - **Private IP:** Used inside internal VPCs/LANs (`10.x.x.x`, `172.16.x.x`, `192.168.x.x`)—e.g., your Spring Boot pod `10.0.2.15` talking to PostgreSQL `10.0.3.42` without exposing the database to the internet.
- **Example:** Trying to connect to a server without an IP is like mailing a letter with no street address.

---

### 3. DNS (Domain Name System)
- **What it is:** The "phonebook of the internet" that translates human-readable domain names (`api.linkedin.com`) into machine-routable IP addresses (`108.174.10.10`).
- **How a DNS lookup works (with caching):**
  1. Browser / OS checks local DNS cache (respecting **TTL** — Time To Live).
  2. If miss -> ISP / Recursive Resolver (`8.8.8.8` or `1.1.1.1`).
  3. Resolver walks Root Server -> TLD Server (`.com`) -> Authoritative Name Server (`linkedin.com`) and caches the `A` (IPv4) or `AAAA` (IPv6) record.
- **Example:** During a multi-region outage, AWS Route 53 DNS updates `api.example.com` from `us-east-1` IP to `eu-central-1` IP. Keeping DNS TTL low (e.g., `30s`–`60s`) ensures clients switch regions quickly instead of caching a dead IP for 24 hours.

---

### 4. Proxy vs Reverse Proxy
- **Forward Proxy (Client-side):** Sits in front of *clients* and acts on their behalf to reach the internet. The destination server sees the proxy's IP, not the user's IP.
  - *Example:* Corporate firewall blocking social media, or a VPN hiding your home IP.
- **Reverse Proxy (Server-side):** Sits in front of *backend servers* and accepts requests from clients on the servers' behalf. Clients never know which internal backend IP served them.
  - *Example:* **Nginx** or **Cloudflare** terminating TLS/HTTPS, compressing gzip responses, caching static assets, and forwarding `/api/*` internally to Spring Boot on `localhost:8080`.

```mermaid
flowchart LR
    subgraph Forward["Forward Proxy (Protects/Hides Client)"]
        C1["Client"] --> FP["Forward Proxy"] --> Internet1["Internet Servers"]
    end
    subgraph Reverse["Reverse Proxy (Protects/Routes Backend)"]
        C2["Internet Clients"] --> RP["Reverse Proxy (Nginx)"] --> S1["Backend Server 1"]
        RP --> S2["Backend Server 2"]
    end
```

---

### 5. Latency
- **What it is:** The time elapsed between sending a request and receiving the first/complete response (typically measured in milliseconds, **ms**). Distinct from **Throughput** (requests/sec).
- **Important Latency Numbers Every Engineer Should Know:**
  - L1 CPU cache / RAM read: nanoseconds (`~1–100 ns`)
  - Local Redis in-memory `GET`: `< 1 ms`
  - Indexed PostgreSQL query inside same AZ: `1–5 ms`
  - NVMe SSD random read: `~0.1 ms`; HDD seek: `~5–10 ms`
  - Cross-continental network round trip (India <-> US): `~180–210 ms`
- **Percentiles (`p50`, `p95`, `p99`):** Averages hide tail pain. If 99 requests take `10 ms` and 1 takes `5,000 ms`, average is `60 ms`—yet **p99 is 5 seconds**! Always design SLAs around `p95`/`p99`.

---

### 6. HTTP / HTTPS
- **HTTP (HyperText Transfer Protocol):** Stateless application-layer request/response protocol built over TCP (HTTP/1.1, HTTP/2 multiplexing) or QUIC/UDP (HTTP/3).
  - Verbs: `GET` (read), `POST` (create/action), `PUT` (full replace), `PATCH` (partial update), `DELETE` (remove).
  - Status codes: `2xx` Success (`200 OK`, `201 Created`), `3xx` Redirect, `4xx` Client Error (`400 Bad Request`, `401 Unauthorized`, `403 Forbidden`, `404 Not Found`, `429 Too Many Requests`), `5xx` Server Error (`500`, `502 Bad Gateway`, `503 Service Unavailable`).
- **HTTPS (`HTTP + TLS`):** Encrypts traffic in transit, guarantees data integrity, and verifies server identity via digital certificates so public Wi-Fi eavesdroppers cannot steal JWTs or credit cards.
- **Example:** Submitting a checkout form (`POST /orders`) sends a TLS-encrypted HTTP payload and receives `201 Created` with `{"orderId": 9812}`.

---

### 7. APIs (Application Programming Interfaces)
- **What it is:** A formal contract defining *how* two software components communicate—available operations, input shapes, output shapes, and error codes—hiding internal implementation details.
- **Why it matters:** Lets a React web app, iOS app, and partner server all consume the exact same backend capability without knowing whether it runs Java + PostgreSQL or Go + MySQL.
- **Example:** A Payment Gateway API exposes `charge(amount, currency, token)` -> `TransactionResult`; callers don't touch Visa/Mastercard banking rails directly.

---

### 8. REST API (Representational State Transfer)
- **What it is:** An architectural style over HTTP modeling entities as **resources** (nouns in URLs) manipulated via standard HTTP verbs and stateless JSON payloads.
- **Example:**
  - `GET /api/v1/users/42` -> fetch user 42
  - `POST /api/v1/users` -> create new user
  - `PATCH /api/v1/users/42` -> update email
  - `DELETE /api/v1/users/42` -> delete user
- **Trade-offs:** Simple, HTTP-cacheable (`ETag`, `Cache-Control`), universally supported—but prone to **over-fetching** (returning 30 fields when mobile only needs `name`) or **under-fetching** (requiring 3 separate calls: `/user`, `/orders`, `/items`).

---

### 9. GraphQL
- **What it is:** A strongly typed API query language and runtime (single `/graphql` endpoint) where the **client specifies the exact fields** it wants in a single request.
- **Example:** Mobile app needs only user name and latest 2 order totals:
```graphql
query {
  user(id: "42") {
    name
    orders(limit: 2) {
      id
      totalCents
    }
  }
}
```
- **REST vs GraphQL:** Use **GraphQL** when diverse clients (web, mobile, TV) need flexible nested views from one graph; use **REST** (or gRPC) for simple CRUD, HTTP CDN caching, file uploads, and internal service-to-service APIs. Watch out for the **N+1 resolver problem** (solved via `DataLoader`) and deep-query DoS attacks.

---

### 10. Databases
- **What it is:** Organized, durable storage systems engineered to insert, query, update, and persist data safely on disk/memory with concurrency control and crash recovery.
- **Why not plain files (`CSV`/`JSON` on disk)?** Files lack atomic multi-user concurrency control, fast random indexed lookups, crash-safe write-ahead logs (WAL), and declarative querying.
- **Example:** When two buyers purchase the last concert ticket simultaneously, a database ensures only one transaction commits while the other cleanly fails—something raw file writes corrupt.

---

## Part 2: Scaling & Database Architecture (11–20)

### 11. SQL vs NoSQL
| Dimension | SQL (Relational: PostgreSQL, MySQL) | NoSQL (MongoDB, DynamoDB, Cassandra, Redis) |
|---|---|---|
| **Data Model** | Fixed/strict schema tables with rows, columns, and foreign-key relations | Document (JSON), Key-Value, Wide-Column, or Graph |
| **Transactions** | Full **ACID** guarantees across multiple rows/tables | Often single-document ACID or eventual consistency |
| **Scaling** | Vertical + Read Replicas + Sharding (harder joins across shards) | Built natively for horizontal auto-sharding |
| **Best For** | Banking ledgers, e-commerce orders, inventory, SaaS | Chat message logs (Cassandra), shopping carts (DynamoDB), product catalogs (MongoDB), caching (Redis) |

- **Example:** Store **user accounts and payments** in PostgreSQL (strict ACID & relations) and store **high-volume IoT telemetry or social posts** in Cassandra/DynamoDB.

---

### 12. Vertical Scaling (Scale-Up)
- **What it is:** Adding more power (**CPU, RAM, faster NVMe SSD**) to a *single* existing machine (e.g., upgrading AWS RDS from `4 vCPU / 16 GB RAM` to `64 vCPU / 256 GB RAM`).
- **Pros:** Zero application code changes; no distributed consensus complexity.
- **Cons:** Hard physical/cost ceiling (cannot scale infinitely), exponential hardware pricing, and still leaves a **Single Point of Failure (SPOF)** if that one machine dies.
- **Example:** Upgrading a single PostgreSQL instance to handle growth from 10k to 200k DAU before touching sharding.

---

### 13. Horizontal Scaling (Scale-Out)
- **What it is:** Adding *more machines/instances* (e.g., running 20 small Spring Boot containers behind a Load Balancer instead of 1 giant server).
- **Pros:** Theoretically unlimited scaling, fault tolerance (if 1 of 20 nodes crashes, 19 stay up), cheap commodity hardware.
- **Cons:** Requires **stateless application servers** (store sessions in Redis, not local RAM) and introduces distributed challenges (load balancing, data partitioning, network latency).
- **Example:** Kubernetes Horizontal Pod Autoscaler spinning up 5 -> 40 API pods during an e-commerce Black Friday spike.

---

### 14. Load Balancers
- **What it is:** A traffic router sitting in front of multiple backend servers that distributes incoming requests evenly and automatically stops routing to unhealthy nodes (via `/health` checks).
- **Common Algorithms:**
  - **Round Robin:** Requests go sequentially `S1 -> S2 -> S3 -> S1` (good when servers are identical).
  - **Least Connections:** Sends request to the server with fewest active connections (ideal for varying request durations / WebSockets).
  - **IP Hash / Consistent Hashing:** Maps client IP/key consistently to the same server (useful for sticky caches).
- **L4 vs L7 Load Balancing:** **L4 (Transport)** routes fast on IP + TCP port without inspecting payloads; **L7 (Application)** inspects HTTP URLs/headers/cookies (e.g., `/video/*` -> Video Cluster, `/api/*` -> API Cluster).

---

### 15. Database Indexing
- **What it is:** A separate lookup data structure (most commonly a **B+Tree**) maintained by the database so queries jump directly to matching rows in $O(\log N)$ instead of scanning millions of rows sequentially ($O(N)$).
- **Analogy:** The index at the back of a 1,000-page textbook—looking up `"Kafka"` takes seconds instead of flipping every single page.
- **Example:**
```sql
-- Without index: scans 10M rows (~2,000 ms)
-- With index: B+Tree seek (~1 ms)
CREATE INDEX idx_orders_user_created ON orders (user_id, created_at DESC);
```
- **Trade-off:** Indexes speed up **Reads (`SELECT`)** dramatically, but slightly slow down **Writes (`INSERT`/`UPDATE`/`DELETE`)** and consume extra disk/RAM because every write must update the B+Tree too.

---

### 16. Replication
- **What it is:** Maintaining live copies of the same database across multiple servers.
- **Primary-Replica (Leader-Follower):**
  - All **Writes** go to the **Primary**, which streams change logs (`WAL` in PostgreSQL, `binlog` in MySQL) to **Read Replicas**.
  - All **Reads** scale horizontally across multiple Read Replicas.
- **Synchronous vs Asynchronous:**
  - **Synchronous:** Primary waits for replica ack before returning `COMMIT` -> zero data loss (`RPO = 0`), higher write latency.
  - **Asynchronous:** Primary commits immediately and ships logs in background -> fast writes, slight **replication lag** (user updates profile and briefly reads stale data from replica).

```mermaid
flowchart LR
    App["Backend Service"] -->|"Writes (INSERT/UPDATE)"| Primary[("Primary DB")]
    App -->|"Reads (SELECT)"| Replica1[("Read Replica 1")]
    App -->|"Reads (SELECT)"| Replica2[("Read Replica 2")]
    Primary -->|"WAL / Binlog Stream"| Replica1
    Primary -->|"WAL / Binlog Stream"| Replica2
```

---

### 17. Sharding (Horizontal Partitioning)
- **What it is:** Splitting a massive table *row-wise* across **multiple independent database servers (shards)** when one server's disk or write throughput hits its limit. Each shard holds a distinct subset of rows.
- **Example (Sharding by `user_id % 4` or Hash Ring):**
  - Shard 0: `user_id` 1–25M
  - Shard 1: `user_id` 25M–50M
  - Shard 2: `user_id` 50M–75M
  - Shard 3: `user_id` 75M–100M
- **Challenges:** Choosing a bad shard key creates **Hot Shards** (e.g., sharding Instagram by `country` overloads the India/US shard while Antarctica sits idle); **Cross-shard JOINs** and distributed transactions become slow/complex; **Resharding** requires Consistent Hashing to avoid moving 90% of data.

---

### 18. Vertical Partitioning
- **What it is:** Splitting a wide table *column-wise* into separate tables (or services) based on access frequency or data size—keeping hot small columns together and moving heavy/rarely accessed columns out.
- **Example:** A `users` table has `id, name, email` (queried on every page load) plus `bio_essay, profile_pic_blob, settings_json` (rarely loaded). Splitting into `user_core(id, name, email)` and `user_profiles(user_id, bio_essay, ...)` keeps `user_core` compact so far more rows fit inside PostgreSQL's RAM buffer pool!

---

### 19. Caching
- **What it is:** Storing copies of frequently read or expensive-to-compute data in ultra-fast **in-memory** storage (**Redis**, **Memcached**, or local **Caffeine**) so requests finish in `< 1 ms` instead of hitting disk.
- **Cache-Aside Pattern (Most Common):**
  1. App checks `Redis.get("product:42")`.
  2. **Cache Hit:** Return immediately.
  3. **Cache Miss:** Query PostgreSQL -> store result in Redis with a **TTL** (e.g. `300s`) -> return to client.
  4. **On Write:** Update DB and `DELETE` the cache key.
- **Eviction Policies:** **LRU** (Least Recently Used — evicts coldest key when RAM fills), **LFU** (Least Frequently Used), **TTL** expiration. Watch out for **Cache Stampede** (many requests missing an expired hot key simultaneously).

---

### 20. Denormalization
- **What it is:** Intentionally duplicating data or storing pre-computed values across tables to eliminate expensive multi-table `JOIN`s on read-heavy workloads.
- **Normalized (3NF):** `orders` stores `user_id`, requiring a `JOIN users` every time you display `"Order #99 by Alice"`.
- **Denormalized:** `orders` also stores `customer_name_snapshot` and `like_count` directly on `posts` (instead of running `SELECT COUNT(*) FROM likes WHERE post_id = ?` on every feed load!).
- **Trade-off:** Dramatically faster reads, **at the cost of extra storage and write complexity** (if Alice renames her account, you must update or sync duplicated copies—or accept snapshots).

---

## Part 3: Distributed Systems & Reliability (21–30)

### 21. CAP Theorem
- **What it states:** A distributed data store can guarantee at most **two** of three properties simultaneously:
  - **C (Consistency):** Every read receives the most recent write (linearizability).
  - **A (Availability):** Every non-failing node returns a non-error response (even if stale).
  - **P (Partition Tolerance):** The system continues operating despite network drops/delays between nodes.
- **Practical Reality:** Because network partitions (`P`) *always* happen in real cloud data centers, you really choose between **CP** or **AP** during a network split:
  - **CP (Consistency over Availability):** Banking ledgers, ZooKeeper/etcd, single-leader PostgreSQL with sync quorum—rejects writes on the isolated side rather than risking conflicting balances.
  - **AP (Availability over Consistency):** Cassandra, DynamoDB—keeps accepting reads/writes on both sides and reconciles later (eventual consistency), ideal for shopping carts or social likes.

---

### 22. Blob Storage (Object Storage)
- **What it is:** Scalable storage designed for unstructured binary large objects ("BLOBs")—images, videos, PDFs, backups, Parquet logs—accessed via HTTP keys rather than SQL rows (e.g., **AWS S3**, **Google Cloud Storage**, **MinIO**).
- **Why not store videos/images inside PostgreSQL `BYTEA`?** Blobs bloat database backups, pollute RAM buffers, and cost 10x more per GB than S3.
- **Example (Instagram / YouTube):** Store the actual photo/video file in **AWS S3** (`s3://media-bucket/u42/photo99.jpg`) via **Pre-Signed Upload URLs**, and store only the lightweight string URL + metadata inside PostgreSQL.

---

### 23. CDN (Content Delivery Network)
- **What it is:** A globally distributed network of **edge caching servers** placed physically close to users (Mumbai, London, Tokyo, Virginia) that cache static assets (`JS`, `CSS`, images, video chunks) at the edge.
- **Why it matters:** Without a CDN, a user in Mumbai fetching a 5 MB YouTube thumbnail or React bundle from an origin server in Virginia pays ~200 ms RTT per round-trip and slams your origin bandwidth. With **Cloudflare / CloudFront**, the Mumbai edge node serves it in `< 15 ms` with 95%+ cache hit rates.
- **Push vs Pull CDN:**
  - **Pull (Common):** Edge fetches from S3/origin on the first local miss, then caches until `Cache-Control` TTL expires.
  - **Push:** You proactively upload critical/rarely changing files directly to edge nodes.

---

### 24. WebSockets
- **What it is:** A persistent, **full-duplex (two-way)** TCP connection upgraded from HTTP (`ws://` / `wss://`) where both client and server can push messages to each other anytime with minimal header overhead.
- **Polling vs Long-Polling vs SSE vs WebSockets:**
  - **Short Polling:** Client asks `"Any new messages?"` every 2s -> wastes battery & server CPU.
  - **SSE (Server-Sent Events):** Unidirectional (Server -> Client) over plain HTTP (great for stock tickers / AI token streaming).
  - **WebSockets:** True bidirectional low-latency stream.
- **Example:** **WhatsApp**, live collaborative editing (Google Docs), multiplayer games, and live stock order books use WebSockets so `"Typing..."` and instant chat messages arrive in milliseconds.

---

### 25. Webhooks
- **What it is:** **"Reverse APIs"** (event-driven HTTP callbacks): instead of your server polling Stripe every 5 seconds asking `"Did payment succeed?"`, you register a URL (`https://api.myapp.com/webhooks/stripe`) and Stripe sends an HTTP `POST` to your server the instant payment finishes!
- **Production Rules:**
  1. Always verify the cryptographic HMAC signature header (`Stripe-Signature`) to prove the sender is genuine.
  2. Respond `200 OK` fast (enqueue heavy work onto Kafka/SQS) and handle duplicate deliveries **idempotently**!

---

### 26. Microservices
- **What it is:** An architectural style structuring an application as a collection of small, independently deployable services organized around business capabilities (`User Service`, `Order Service`, `Payment Service`), each owning its **own private database**.
- **Monolith vs Microservices:**
  - **Monolith:** One codebase/deployment; fast in-process method calls, simple ACID transactions, zero network hops—best for early-stage/small teams.
  - **Microservices:** Independent scaling (scale `Video Transcoder` to 100 pods without scaling `Auth`), fault isolation, team autonomy—at the cost of network latency, distributed tracing, and Saga eventual consistency.

```mermaid
flowchart TB
    GW["API Gateway"] --> US["User Service"] --> UDB[("User DB")]
    GW --> OS["Order Service"] --> ODB[("Order DB")]
    OS -->|"Async Event"| MQ["Kafka"]
    MQ --> PS["Payment Service"] --> PDB[("Payment DB")]
```

---

### 27. Message Queues (and Event Streaming)
- **What it is:** An asynchronous buffer (**RabbitMQ**, **AWS SQS**, **Apache Kafka**) placed between **Producers** and **Consumers** to decouple services, absorb traffic spikes, and process slow background tasks reliably.
- **Three Major Benefits:**
  1. **Decoupling & Fast Response:** When a user uploads a YouTube video or places an order, the API enqueues `"ProcessVideo"` / `"SendConfirmationEmail"` and returns `202 Accepted` in `20 ms` instead of blocking for 60 seconds.
  2. **Load Leveling (Spike Smoothing):** If 100k orders hit during a flash sale, the queue buffers them safely while workers consume at a steady DB-safe rate.
  3. **Retry & Dead Letter Queue (DLQ):** Failed messages retry automatically and move to a DLQ for inspection instead of vanishing.

---

### 28. Rate Limiting
- **What it is:** Controlling the maximum number of requests a user, IP, or API key can make within a time window (returning HTTP **`429 Too Many Requests`** when exceeded).
- **Why it matters:** Protects servers from DDoS attacks, brute-force password guessing, web scraping, and noisy-neighbor tenants exhausting DB pools.
- **Popular Algorithms (typically backed by **Redis** across distributed gateways):**
  - **Token Bucket:** Tokens refill at rate $R$ up to burst capacity $B$—allows short bursts cleanly (used by Stripe/AWS).
  - **Sliding Window Log / Counter:** Prevents boundary double-burst spikes seen in naive Fixed Windows.
- **Example:** Allow `100 requests / minute` per `api_key`, and `5 login attempts / 15 minutes` per IP.

---

### 29. API Gateways
- **What it is:** A single, unified front door for all client traffic entering a microservices system (e.g., **Kong**, **AWS API Gateway**, **Envoy**, **Spring Cloud Gateway**).
- **What it centralizes (Cross-Cutting Concerns):**
  - Request routing (`/users/**` -> User Service, `/orders/**` -> Order Service)
  - Authentication & JWT validation
  - Rate limiting & IP allowlisting
  - SSL termination, CORS, request/response aggregation, and correlation-ID logging
- **Why it matters:** Individual microservices don't have to duplicate auth, rate-limiting, and TLS logic in 20 different codebases.

---

### 30. Idempotency
- **What it is:** A property where executing the **same operation multiple times produces the exact same outcome** as executing it once ($f(f(x)) = f(x)$).
- **HTTP Context:** `GET`, `PUT`, and `DELETE` are naturally idempotent; `POST` (create order / charge card) is **not** idempotent unless engineered to be!
- **Why it matters:** On flaky mobile networks, a user taps **"Pay ₹5,000"**, the gateway times out at the client, and the client/browser retries `POST /payments`—without idempotency, you **double-charge the customer**!
- **Production Implementation (`Idempotency-Key`):**
  1. Client generates a UUID (`Idempotency-Key: 7f9c-...`) once per checkout attempt and sends it in the HTTP header.
  2. Server saves `(idempotency_key)` with a **Database `UNIQUE` constraint** (or Redis `SET NX`) inside the same ACID transaction as the payment/order.
  3. On retry, the duplicate `idempotency_key` hits the unique constraint and returns the **saved original response** (`200 OK`) without charging again!

---

## Putting All 30 Concepts Together: End-to-End Request Flow

Trace what happens when a customer buys an item on an E-Commerce app:
1. Mobile **Client (1)** resolves `shop.example.com` via **DNS (3)** to an **IP Address (2)** belonging to the **CDN (23)** / **Load Balancer (14)** & **Reverse Proxy (4)**.
2. Product images stream rapidly from **Blob Storage / S3 (22)** cached at the **CDN (23)** edge; product JSON hits **Redis Caching (19)** in `< 1 ms` **Latency (5)**.
3. User clicks **Checkout** -> sends **HTTPS (6)** **REST API (8)** `POST /orders` carrying an **`Idempotency-Key` (30)** header.
4. **API Gateway (29)** verifies the JWT, applies **Rate Limiting (28)**, and forwards to the **Order Microservice (26)** (scaled via **Horizontal Scaling (13)**).
5. Order Service saves to a **SQL Database (10, 11)** (**PostgreSQL** with **Database Indexing (15)**, **Replication (16)** for reads, **Sharding (17)** / **Vertical Partitioning (18)** as it scales, obeying **CAP Theorem (21)** CP trade-offs for money).
6. Order Service pushes an event to a **Message Queue / Kafka (27)**; Stripe later calls back via a **Webhook (25)**; and the user sees live delivery tracking updates over **WebSockets (24)**!
