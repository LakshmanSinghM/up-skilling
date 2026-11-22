# 01. HikariCP Production Tuning & Hibernate 6 Persistence Context Internals

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct **HikariCP** zero-overhead connection leasing and configure production-grade connection lifecycle timeouts.
- Trace an entity across the four Hibernate lifecycle states: **Transient**, **Managed**, **Detached**, and **Removed**.
- Explain how Hibernate 6 executes **Automatic Dirty Checking** and synchronizes state via `flush()`.
- Configure JDBC statement batching (`batch_size`, `order_inserts`, `order_updates`) to accelerate write throughput by $10\times$.

---

## 2. HikariCP: High-Performance Connection Pooling

HikariCP is the default connection pool in Spring Boot. It achieves microsecond lease times through aggressive byte-level bytecode generation and lock-free thread-local caching:

```mermaid
flowchart TD
    subgraph SpringApp["Spring Boot Application Thread"]
        Service["Service Method (@Transactional)"]
    end

    subgraph HikariCP["HikariCP Pool Engine"]
        FastList["ThreadLocal Cached Connection (Fast Path)"]
        SharedPool["Shared Bag of Physical DB Connections"]
        LeakDetector["LeakTask (Timer Thread)"]
    end

    Service -->|1. getConnection()| FastList
    FastList -.->|Miss| SharedPool
    SharedPool -->|2. Lease Physical Socket| Service
    Service -.->|3. If checked out > leakDetectionThreshold| LeakDetector
    LeakDetector -->|Log Alert & Stack Trace!| Log[("Application Logs")]
```

### Complete Production `application.yml` Setup:
```yaml
spring:
  datasource:
    url: jdbc:postgresql://localhost:5432/production_db?sslmode=verify-full
    username: app_readwrite
    password: ${DB_PASSWORD}
    driver-class-name: org.postgresql.Driver
    hikari:
      pool-name: ProductionPool
      maximum-pool-size: 20
      minimum-idle: 10
      connection-timeout: 30000
      idle-timeout: 600000
      max-lifetime: 1800000
      leak-detection-threshold: 2000
  jpa:
    open-in-view: false # CRITICAL: Disables OSIV connection holding!
    properties:
      hibernate:
        # JDBC Write Batching Optimization
        jdbc:
          batch_size: 50
          order_inserts: true
          order_updates: true
          batch_versioned_data: true
        generate_statistics: false
```

---

## 3. Hibernate 6 Entity Lifecycle & First-Level Cache

The **Persistence Context** (EntityManager) acts as a transactional first-level cache ($\mathcal{O}(1)$ identity map) ensuring that within a single transaction, the same database row maps to exactly **one Java object instance**:

```mermaid
stateDiagram-v2
    [*] --> Transient: new UserEntity()
    Transient --> Managed: em.persist()
    Managed --> Detached: em.detach() / tx.commit() / em.close()
    Detached --> Managed: em.merge()
    Managed --> Removed: em.remove()
    Removed --> [*]: tx.commit() (DELETE issued)
```

### The 4 Entity States:
1. **Transient**: New Java object (`new Customer()`). Has no database ID and is not associated with any persistence context.
2. **Managed**: Entity is tracked by the Persistence Context. Any setter called on this object will be automatically detected and written to the database on transaction commit (**Automatic Dirty Checking**)!
3. **Detached**: The transaction committed or `em.clear()` was called. The Java object exists, but changes to its fields are no longer tracked.
4. **Removed**: Marked for deletion via `em.remove()`. A SQL `DELETE` will be executed during flush.

---

## 4. `flush()` vs. `commit()`: The Flush Order

A common misconception is that calling `repository.save()` immediately issues a SQL `INSERT` to the database.
In reality:
- `repository.save()` only puts the entity in **Managed** state inside the first-level cache.
- SQL statements are buffered in memory and sent to the database only during **`flush()`**.
- `flush()` synchronizes in-memory entity changes with the database connection (without committing the database transaction).
- `commit()` commits the physical database transaction.

### Hibernate's Deterministic Flush Action Order:
When `flush()` executes, Hibernate executes statements in this exact order to prevent foreign key constraint violations:
1. `OrphanRemovalAction`
2. `EntityInsertAction`
3. `EntityUpdateAction`
4. `CollectionRemoveAction`
5. `CollectionUpdateAction`
6. `CollectionRecreateAction`
7. `EntityDeleteAction`

---

## 5. JDBC Batching: From 1,000 Network Roundtrips to 20

Without batching, saving 1,000 entities sends 1,000 separate TCP network packets to PostgreSQL:

```mermaid
flowchart TD
    subgraph WithoutBatching["Without Batching (1,000 Network Roundtrips)"]
        W1["INSERT 1 -> DB ACK (1ms)"] --> W2["INSERT 2 -> DB ACK (1ms)"] --> W1000["... -> Total Time: ~1,200 ms"]
    end

    subgraph WithBatching["With JDBC Batching (batch_size = 50)"]
        B1["Batch of 50 INSERTs -> Single DB Roundtrip (3ms)"] --> B20["... 20 Network Roundtrips -> Total Time: ~65 ms!"]
    end
```

> [!IMPORTANT]
> **The `GenerationType.IDENTITY` Trap:**
> If an entity uses `@GeneratedValue(strategy = GenerationType.IDENTITY)`, **Hibernate silently disables JDBC batching** for `INSERT` statements!
> *Why?* Hibernate must immediately execute the SQL `INSERT` to obtain the database-generated ID via `SELECT currval()` or `RETURNING id` to populate the entity's `@Id` field before returning.
> *Solution*: In PostgreSQL, use **`GenerationType.SEQUENCE`** with a sequence allocation size matching the batch size:
> ```java
> @Id
> @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "order_seq_gen")
> @SequenceGenerator(name = "order_seq_gen", sequenceName = "order_seq", allocationSize = 50)
> private Long id;
> ```
