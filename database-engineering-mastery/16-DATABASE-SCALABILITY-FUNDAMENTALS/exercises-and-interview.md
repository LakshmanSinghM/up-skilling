# Module 16: Database Scalability Fundamentals — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Tail Latency Calculation
An e-commerce homepage makes 30 parallel database queries across several microservice domains to construct the dashboard (user profile, cart badge, recommendations, active sales, notifications).
Each individual database query has a $p99$ latency SLA of 100ms (meaning only $1\%$ of queries exceed 100ms).
Calculate the probability that an end user loading the homepage experiences a response time exceeding 100ms due to tail latency.

#### Solution:
$$\text{Probability of any single query succeeding within 100ms} = 1 - 0.01 = 0.99$$
$$\text{Probability that ALL 30 queries succeed within 100ms} = (0.99)^{30} \approx 0.7397 \text{ (73.97\%)}$$
$$\text{Probability that at least ONE query exceeds 100ms} = 1 - 0.7397 = 0.2603 \text{ (26.03\%)}$$
- **Result**: More than **$1 \text{ out of every } 4 \text{ users}$** ($26\%$) will experience latency exceeding 100ms, even though every individual microservice database operates strictly within its "99% SLA"!
- **Architectural Fix**: Implement Hedged Requests, aggressive Redis caching, and circuit breakers.

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: What is the difference between Read Scaling and Write Scaling, and why is Write Scaling fundamentally harder?
**Answer:**
- **Read Scaling** involves adding read-only replicas using asynchronous physical/logical replication or caching reads in Redis. It is relatively straightforward because read replicas do not need to coordinate writes or acquire distributed locks.
- **Write Scaling** requires handling mutations across multiple nodes. Because relational databases guarantee ACID consistency, multiple write nodes must either execute distributed consensus protocols (Raft/Paxos) or shard the dataset so each write node exclusively owns a subset of the keyspace. Write scaling introduces cross-shard joins, distributed two-phase commit, network partitions, and complex rebalancing, making it orders of magnitude more complex than read scaling.

---

### Q2: What is the "Concurrency Knee" in database load testing?
**Answer:**
The Concurrency Knee is the point on a throughput vs. concurrent client connections graph where adding additional concurrent connections ceases to increase Transactions Per Second (TPS) and instead begins causing throughput degradation and exponential latency spikes.
It occurs because hardware resources (CPU cores, memory channels, disk IOPS) become fully saturated. Competing threads spend more time in kernel context-switching, CPU cache line invalidation, and waiting on spinlocks/mutexes than executing SQL statements. Identifying this knee via `pgbench` or `sysbench` allows architects to set the optimal maximum pool size for connection poolers like HikariCP or PgBouncer.
