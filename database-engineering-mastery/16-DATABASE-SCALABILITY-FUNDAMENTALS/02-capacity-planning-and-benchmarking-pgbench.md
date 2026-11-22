# 02. Capacity Planning & Benchmarking with pgbench & sysbench

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Benchmark PostgreSQL performance using **`pgbench`** under standard TPC-B transactional workloads.
- Benchmark MySQL InnoDB performance using **`sysbench`**.
- Measure the concurrency knee where additional client connections cause throughput collapse.
- Translate benchmark telemetry into real-world server sizing and capacity limits.

---

## 2. Benchmarking PostgreSQL with `pgbench`

`pgbench` is PostgreSQL's built-in benchmarking tool modeled after TPC-B (simulating account balance updates across multiple banking branches):

### Step 1: Initialize Benchmark Schema at Scale 50
```bash
# -s 50 generates 5,000,000 accounts (~800 MB table size)
pgbench -i -s 50 -h localhost -p 5432 -U postgres benchmark_db
```

### Step 2: Run Read-Write Stress Test
```bash
# -c 20 concurrent clients, -j 4 worker threads, -T 60 seconds duration
pgbench -c 20 -j 4 -T 60 -h localhost -p 5432 -U postgres benchmark_db
```

### Sample Output Breakdown:
```text
transaction type: <builtin: TPC-B (sort of)>
scaling factor: 50
query mode: simple
number of clients: 20
number of threads: 4
maximum number of tries: 1
duration: 60 s
number of transactions actually processed: 184520
latency average = 6.495 ms
latency stddev = 3.120 ms
initial connection time = 12.350 ms
tps = 3078.654812 (without initial connection time)
```

### Step 3: Run Read-Only Stress Test (`-S`)
```bash
# -S executes pure SELECT queries (Index seek on accounts by id)
pgbench -S -c 50 -j 4 -T 60 -h localhost -p 5432 -U postgres benchmark_db
# Output: tps = 48,250.32 (with 0.95ms latency)
```

---

## 3. Benchmarking MySQL InnoDB with `sysbench`

`sysbench` is the standard multi-threaded benchmark tool for MySQL:

```bash
# 1. Prepare 10 tables with 1,000,000 rows each
sysbench oltp_read_write \
  --mysql-host=127.0.0.1 \
  --mysql-port=3306 \
  --mysql-user=root \
  --mysql-password=root \
  --mysql-db=benchmark_db \
  --tables=10 \
  --table-size=1000000 \
  prepare

# 2. Run Read-Write benchmark with 32 threads for 60 seconds
sysbench oltp_read_write \
  --mysql-host=127.0.0.1 \
  --mysql-user=root \
  --mysql-password=root \
  --mysql-db=benchmark_db \
  --threads=32 \
  --time=60 \
  run
```

---

## 4. The Concurrency Knee Curve

When benchmarking across increasing client connections ($1, 5, 10, 25, 50, 100, 200, 500$):

```mermaid
xychart-beta
    title "Throughput (TPS) vs. Concurrent Client Connections"
    x-axis [1, 5, 10, 20, 30, 50, 100, 200, 500]
    y-axis "Transactions Per Second (TPS)" 0 --> 5000
    line [500, 1800, 3200, 4800, 4750, 4100, 2800, 1600, 750]
```

- **The Optimum Peak (The Knee)**: Occurs around 20–30 connections on an 8-core host ($\approx 4,800 \text{ TPS}$).
- **The Collapse**: Beyond 50 connections, TPS plummets due to lock contention and CPU context switching, proving why **connection pooling** is required!
