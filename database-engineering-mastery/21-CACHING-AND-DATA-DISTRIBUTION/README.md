# Module 21: Caching & Data Distribution with Redis

Welcome to **Module 21: Caching & Data Distribution**. This module covers integrating Redis as an in-memory caching tier to protect primary relational databases from read exhaustion.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Redis Architecture:** In-memory storage, single-threaded event loop, data structures (Strings, Hashes, Lists, Sets, Sorted Sets).
2. **Caching Patterns:** Cache-Aside, Read-Through, Write-Through, Write-Behind (Write-Back).
3. **Cache Invalidation & Consistency:** Dual-write dilemma, TTL strategies, event-driven invalidation.
4. **Failure Scenarios & Defenses:**
   - Cache Stampede (Dog-piling) & probabilistic early expiration
   - Cache Penetration & Bloom Filters
   - Cache Avalanche & jittered expiration
   - Hot Key saturation & local Caffeine caches
5. **Spring Boot Redis Integration:** `@Cacheable`, `@CacheEvict`, RedisTemplate, distributed locks (`Redisson`).
