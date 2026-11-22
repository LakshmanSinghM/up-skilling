# Module 12: Distributed Database Engineering — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Quorum Calculations & Fault Tolerance
A distributed database cluster uses Raft consensus:
1. If the cluster has 5 nodes, what is the minimum quorum size required to elect a leader or commit a write?
2. How many node failures can a 5-node cluster tolerate before losing the ability to process writes?
3. What happens if a network partition splits a 5-node cluster into a 3-node partition and a 2-node partition?

#### Solution:
1. Quorum formula: $Q = \lfloor N/2 \rfloor + 1$. For $N = 5$: $Q = \lfloor 5/2 \rfloor + 1 = 3$ nodes.
2. The cluster can tolerate $F = \lfloor (N - 1) / 2 \rfloor = 2$ simultaneous node failures. With 3 surviving nodes, a quorum of 3 is still achievable.
3. **Partition Behavior**:
   - The **3-node partition** contains a majority quorum ($3 \ge 3$). It elects a leader (or keeps the existing one) and continues processing client reads and writes normally.
   - The **2-node partition** cannot achieve a quorum ($2 < 3$). Nodes in this partition reject client writes and cannot elect a leader. This mathematically prevents **Split-Brain**!

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why is Two-Phase Commit (2PC) considered an anti-pattern for microservice distributed transactions, and what should be used instead?
**Answer:**
2PC is an anti-pattern across microservices for two reasons:
1. **The Blocking Problem**: If the transaction coordinator crashes after participants vote `YES`, all participant databases must hold physical row locks on tables indefinitely until the coordinator recovers, because participants cannot unilaterally abort or commit.
2. **Network Latency & Connection Exhaustion**: Distributed 2PC holds local database connections and locks across multiple network round-trips ($100\text{ms} - 500\text{ms}$). In high-concurrency systems, holding locks for hundreds of milliseconds exhausts database connection pools, causing cascading service outages.
- **Alternative**: The **Saga Pattern** with local ACID transactions and asynchronous compensating actions, or an event-driven choreography via Apache Kafka.

---

### Q2: What is Google Spanner's TrueTime and how does it solve distributed transaction ordering without a single central timestamp oracle?
**Answer:**
In traditional distributed systems, physical timestamps cannot be trusted for transaction ordering because server clocks drift by milliseconds (clock skew). Systems like CockroachDB use Hybrid Logical Clocks, but still require causal coordination.
Google Spanner deployed GPS receivers and atomic clocks into its datacenters to bound clock error $\epsilon$ to typically under 7ms. The TrueTime API returns a time interval: $[t_{\text{earliest}}, t_{\text{latest}}]$.
Spanner guarantees external consistency (linearizability) using the **Commit-Wait Rule**: when a transaction commits at time $t$, Spanner deliberately pauses execution and waits for $2\epsilon$ time before releasing locks and acknowledging the client. This guarantees that any subsequent transaction anywhere in the world will receive a TrueTime interval with $t_{\text{earliest}} > t$, ensuring strict serializability across global datacenters without inter-node clock synchronization chat!
