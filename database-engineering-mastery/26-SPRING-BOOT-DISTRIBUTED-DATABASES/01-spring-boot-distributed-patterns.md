# Module 26: Spring Boot Distributed Databases

## 1. Learning Objectives
- Implement dynamic read/write splitting in Spring Boot 3 using `AbstractRoutingDataSource` and `@Transactional(readOnly = true)`.
- Prevent lazy-connection gotchas (`LazyConnectionDataSourceProxy`) so transactions don't grab a primary connection prematurely.
- Implement Redis-backed distributed locks (`Redisson`) and optimistic retry mechanisms (`Resilience4j`).
- Build a production-ready Transactional Outbox pattern with `@TransactionalEventListener` and scheduled/Debezium relay.

## 2. Prerequisites
- Module 14 (Spring Boot Database Integration), Module 21 (Redis), Module 22 (CDC & Outbox).

## 3. Dynamic Read/Write DataSource Routing Architecture

```mermaid
flowchart TB
    Service["@Transactional(readOnly=true) Service"] --> LazyProxy["LazyConnectionDataSourceProxy"]
    LazyProxy -->|"Resolves DataSource AFTER Tx attributes set"| Router["RoutingDataSource (AbstractRoutingDataSource)"]
    Router -->|"readOnly == false (READ_WRITE)"| PrimaryPool["HikariCP Primary Pool -> PG Primary"]
    Router -->|"readOnly == true (READ_ONLY)"| ReplicaPool["HikariCP Replica Pool -> PG Read Replica"]
```

> **Critical Trap:** By default, Spring's `DataSourceTransactionManager` acquires a JDBC connection *before* inspecting `TransactionSynchronizationManager.isCurrentTransactionReadOnly()` unless you wrap the routing DataSource in **`LazyConnectionDataSourceProxy`**! Without `LazyConnectionDataSourceProxy`, `@Transactional(readOnly = true)` always hits the primary or default pool.

## 4. Complete Spring Boot 3 / Java 17 Implementation

### 4.1 Routing DataSource & Configuration
```java
package com.example.db.routing;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.jdbc.DataSourceBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.datasource.LazyConnectionDataSourceProxy;
import org.springframework.jdbc.datasource.lookup.AbstractRoutingDataSource;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import javax.sql.DataSource;
import java.util.Map;

enum DataSourceType {
    PRIMARY, REPLICA
}

public class ReadWriteRoutingDataSource extends AbstractRoutingDataSource {
    @Override
    protected Object determineCurrentLookupKey() {
        boolean isReadOnly = TransactionSynchronizationManager.isCurrentTransactionReadOnly();
        return isReadOnly ? DataSourceType.REPLICA : DataSourceType.PRIMARY;
    }
}

@Configuration
public class DataSourceRoutingConfig {

    @Bean
    @ConfigurationProperties("app.datasource.primary")
    public DataSource primaryDataSource() {
        return DataSourceBuilder.create().type(HikariDataSource.class).build();
    }

    @Bean
    @ConfigurationProperties("app.datasource.replica")
    public DataSource replicaDataSource() {
        return DataSourceBuilder.create().type(HikariDataSource.class).build();
    }

    @Bean
    public DataSource routingDataSource(
            @Qualifier("primaryDataSource") DataSource primary,
            @Qualifier("replicaDataSource") DataSource replica) {
        ReadWriteRoutingDataSource router = new ReadWriteRoutingDataSource();
        router.setTargetDataSources(Map.of(
            DataSourceType.PRIMARY, primary,
            DataSourceType.REPLICA, replica
        ));
        router.setDefaultTargetDataSource(primary);
        router.afterPropertiesSet();
        return router;
    }

    @Primary
    @Bean
    public DataSource dataSource(@Qualifier("routingDataSource") DataSource routingDataSource) {
        // Essential: delays connection borrow until first SQL execution, after readOnly flag is bound
        return new LazyConnectionDataSourceProxy(routingDataSource);
    }
}
```

### 4.2 Handling Read-Your-Writes After Mutation
If a user updates their profile (`PRIMARY`) and immediately reloads the page (`REPLICA` with 200ms replication lag), they may see stale data. Solutions:
1. Force the read call inside a non-`readOnly` `@Transactional` block (routes to `PRIMARY`).
2. Keep a short-lived session flag / Redis marker (`user:42:recent_write` for 2s) and override `determineCurrentLookupKey()` to return `PRIMARY` while active.

### 4.3 Distributed Locking with Redisson (Cross-Instance Serialization)
```java
package com.example.db.locking;

import org.redisson.api.RLock;
import org.redisson.api.RedissonClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.concurrent.TimeUnit;

@Service
public class PayoutLockService {

    private final RedissonClient redisson;
    private final TransactionTemplate txTemplate;
    private final WalletRepository walletRepo;

    public PayoutLockService(RedissonClient redisson,
                             TransactionTemplate txTemplate,
                             WalletRepository walletRepo) {
        this.redisson = redisson;
        this.txTemplate = txTemplate;
        this.walletRepo = walletRepo;
    }

    public void processPayout(Long accountId, long amountCents) {
        RLock lock = redisson.getLock("lock:payout:account:" + accountId);
        boolean locked = false;
        try {
            // Wait up to 2s to acquire; auto-expire lease after 10s to prevent deadlocks if pod crashes
            locked = lock.tryLock(2, 10, TimeUnit.SECONDS);
            if (!locked) {
                throw new IllegalStateException("Concurrent payout already in progress for account " + accountId);
            }
            // IMPORTANT: Acquire distributed lock OUTSIDE @Transactional, and release AFTER commit!
            txTemplate.executeWithoutResult(status -> {
                Wallet wallet = walletRepo.findById(accountId).orElseThrow();
                wallet.debit(amountCents);
                walletRepo.save(wallet);
            });
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Interrupted while acquiring payout lock", e);
        } finally {
            if (locked && lock.isHeldByCurrentThread()) {
                lock.unlock();
            }
        }
    }
}
```

> **Crucial Concurrency Rule:** Never put `@Transactional` on the outer method that acquires/releases a Redis distributed lock! If `lock.unlock()` runs inside `finally` *before* Spring's `@Transactional` AOP proxy commits to PostgreSQL, Thread 2 can acquire the Redis lock and read the **uncommitted** old balance! Always wrap the DB work inside `TransactionTemplate` *inside* the Redis lock boundary.

### 4.4 Retry & Resilience for Transient Database Errors
```java
package com.example.db.resilience;

import io.github.resilience4j.retry.annotation.Retry;
import org.springframework.dao.CannotAcquireLockException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ResilientTransferService {

    private final AccountRepository accountRepo;

    public ResilientTransferService(AccountRepository accountRepo) {
        this.accountRepo = accountRepo;
    }

    // Retry only on transient serialization / optimistic / deadlock failures — NEVER on business exceptions!
    @Retry(name = "dbTransactionRetry")
    @Transactional
    public void debitWithOptimisticRetry(Long accountId, long amountCents) {
        Account acc = accountRepo.findById(accountId).orElseThrow();
        acc.debit(amountCents);
        accountRepo.saveAndFlush(acc);
    }
}
```

```yaml
# application.yml — Resilience4j retry config
resilience4j:
  retry:
    instances:
      dbTransactionRetry:
        maxAttempts: 4
        waitDuration: 50ms
        enableExponentialBackoff: true
        exponentialBackoffMultiplier: 2
        retryExceptions:
          - org.springframework.dao.OptimisticLockingFailureException
          - org.springframework.dao.CannotAcquireLockException
          - org.springframework.dao.DeadlockLoserDataAccessException
```

## 5. Common Mistakes & Best Practices
- **Mistake:** Disabling `spring.jpa.open-in-view` (`OSIV`) is essential (`spring.jpa.open-in-view: false`). With OSIV enabled, the database connection stays checked out for the entire HTTP response rendering, exhausting HikariCP under slow clients.
- **Mistake:** Calling `@Retryable` / `@Retry` from inside the same class (`this.debitWithOptimisticRetry(...)`) bypasses Spring AOP proxies.
- **Best practice:** Use separate HikariCP pools with distinct `poolName` (`PrimaryPool`, `ReplicaPool`) so Micrometer/Prometheus dashboards track primary vs replica saturation independently.

## 6. Exercises
1. Explain step-by-step why omitting `LazyConnectionDataSourceProxy` breaks `AbstractRoutingDataSource` with `@Transactional(readOnly = true)`.
2. Trace the race condition that occurs when `lock.unlock()` executes before Spring commits a `@Transactional` method.
3. Configure `spring.jpa.open-in-view: false` and `hikari.leak-detection-threshold: 5000` in a Spring Boot 3 project and verify connection leak warnings.
