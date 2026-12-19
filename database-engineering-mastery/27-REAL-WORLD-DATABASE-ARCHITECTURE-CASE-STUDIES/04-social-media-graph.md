# Case Study 04: Global Social Media Graph & Feed Engine

## 1. Requirements & Scale
- **Scale:** 50M users, 10M DAU; average user follows 200 accounts; celebrity accounts have 20M+ followers.
- **Workload:** 100,000 QPS home-feed reads (p99 < 40 ms); 5,000 TPS new posts; graph traversals ("mutual friends", "followers").

## 2. Database Schema (PostgreSQL 16+)

```sql
-- Bidirectional indexed adjacency list for follower graph
CREATE TABLE user_follows (
    follower_id BIGINT NOT NULL,
    followee_id BIGINT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (follower_id, followee_id)
);
-- Fast lookup: "Who follows celebrity X?"
CREATE INDEX idx_follows_followee ON user_follows (followee_id, follower_id);

-- Posts partitioned by created_at (or sharded by author_id)
CREATE TABLE posts (
    post_id     BIGINT PRIMARY KEY, -- Snowflake ID (time-ordered!)
    author_id   BIGINT NOT NULL,
    content     TEXT NOT NULL,
    media_urls  JSONB DEFAULT '[]'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_posts_author_time ON posts (author_id, post_id DESC);
```

## 3. Hybrid Feed Architecture (Fan-Out-on-Write vs Fan-Out-on-Read)

```mermaid
flowchart LR
    Post["New Post by User U"] --> Check{"Followers > 100k? (Celebrity)"}
    Check -->|"No (Normal User)"| Kafka["Kafka Fan-Out Worker"]
    Kafka -->|"LPUSH / ZADD post_id"| RedisFeed["Redis Sorted Set: feed:{follower_id}"]
    Check -->|"Yes (Celebrity)"| CelebrityPosts["Write ONLY to posts / celebrity cache"]
    Reader["Home Feed Request"] --> Merge["Merge Redis Prebuilt Feed + Query Followed Celebrities"]
```

- **Pure Fan-Out-on-Read (`SELECT * FROM posts WHERE author_id IN (SELECT followee_id ...)`):** Slow at read time when following 1,000 users; hammers DB.
- **Pure Fan-Out-on-Write:** When Justin Bieber (50M followers) posts, updating 50M Redis feeds takes minutes and stalls queues!
- **Hybrid Solution (Industry Standard):**
  1. Regular users (< 100k followers): **Fan-out on write** via Kafka into each follower's Redis `ZSET` (`feed:{user_id}` capped at 500 recent post IDs).
  2. Celebrities (≥ 100k followers): **Fan-out on read** — merge their recent cached posts into the user's feed at read time, then hydrate full post payloads via Redis `MGET` + DB fallback.

## 4. Recursive CTE Example (2nd-Degree Connections / Mutuals)
```sql
-- Find mutual friends between User 10 and User 20
SELECT a.followee_id AS mutual_id
FROM user_follows a
JOIN user_follows b ON a.followee_id = b.followee_id
WHERE a.follower_id = 10
  AND b.follower_id = 20;
```
