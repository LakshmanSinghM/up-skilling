# 03. Multi-Datasource Routing: Dynamic Read/Write Splitting in Spring Boot 3

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Architect dynamic Read/Write splitting between a Primary (Master) database and Read Replicas.
- Implement Spring Framework's **`AbstractRoutingDataSource`** to dynamically route SQL queries at runtime.
- Use **`TransactionSynchronizationManager.isCurrentTransactionReadOnly()`** to steer traffic based on `@Transactional(readOnly = true)`.
- Explain why wrapping the routing data source in **`LazyConnectionDataSourceProxy`** is strictly mandatory to prevent premature connection checkout.

---

## 2. Dynamic Routing Architecture

```mermaid
flowchart TD
    Client["Client HTTP Request"] --> Controller["REST Controller"]
    Controller --> Service["Service Layer Method\n@Transactional(readOnly = true/false)"]
    Service --> LazyProxy["1. LazyConnectionDataSourceProxy\n(Defers physical connection checkout until first query!)"]
    LazyProxy --> Router["2. DynamicRoutingDataSource\n(Extends AbstractRoutingDataSource)"]
    Router --> CheckTx{"isCurrentTransactionReadOnly()?"}
    CheckTx -- TRUE --> ReplicaPool["3a. Replica HikariCP Pool\n(PostgreSQL Read Replica)"]
    CheckTx -- FALSE --> PrimaryPool["3b. Primary HikariCP Pool\n(PostgreSQL Primary Master)"]
    ReplicaPool --> ReplicaDB[("Read Replica Database")]
    PrimaryPool --> PrimaryDB[("Primary Database")]
```

---

## 3. The Mandatory `LazyConnectionDataSourceProxy` Rule

By default, Spring Boot acquires a physical JDBC connection from the datasource **before** entering the `@Transactional` boundary:
- When the connection is checked out early, transaction synchronization has **not yet initialized**.
- `TransactionSynchronizationManager.isCurrentTransactionReadOnly()` returns `false` by default.
- *Result*: **100% of read queries are routed to the Primary Master**, completely defeating read replica scaling!

**The Solution**: Wrap the routing data source in `LazyConnectionDataSourceProxy`. This returns an in-memory proxy to Spring. The actual physical connection from either Primary or Replica pool is checked out only when the first SQL statement is physically executed!

---

## 4. Production Spring Boot 3 Implementation

### A. Routing DataSource Implementation
```java
package com.example.dbmastery.routing.config;

import org.springframework.jdbc.datasource.lookup.AbstractRoutingDataSource;
import org.springframework.transaction.support.TransactionSynchronizationManager;

public class DynamicRoutingDataSource extends AbstractRoutingDataSource {

    public enum DataSourceType {
        PRIMARY,
        REPLICA
    }

    @Override
    protected Object determineCurrentLookupKey() {
        boolean isReadOnly = TransactionSynchronizationManager.isCurrentTransactionReadOnly();
        return isReadOnly ? DataSourceType.REPLICA : DataSourceType.PRIMARY;
    }
}
```

---

### B. Complete Multi-DataSource Spring Configuration
```java
package com.example.dbmastery.routing.config;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.datasource.LazyConnectionDataSourceProxy;

import javax.sql.DataSource;
import java.util.HashMap;
import java.util.Map;

@Configuration
public class DataSourceRoutingConfiguration {

    @Bean
    @ConfigurationProperties("spring.datasource.primary")
    public DataSourceProperties primaryProperties() {
        return new DataSourceProperties();
    }

    @Bean
    @ConfigurationProperties("spring.datasource.replica")
    public DataSourceProperties replicaProperties() {
        return new DataSourceProperties();
    }

    @Bean(name = "primaryDataSource")
    public DataSource primaryDataSource() {
        return primaryProperties().initializeDataSourceBuilder().type(HikariDataSource.class).build();
    }

    @Bean(name = "replicaDataSource")
    public DataSource replicaDataSource() {
        return replicaProperties().initializeDataSourceBuilder().type(HikariDataSource.class).build();
    }

    @Bean(name = "routingDataSource")
    public DataSource routingDataSource(
        @Qualifier("primaryDataSource") DataSource primary,
        @Qualifier("replicaDataSource") DataSource replica
    ) {
        DynamicRoutingDataSource routingDataSource = new DynamicRoutingDataSource();
        Map<Object, Object> targetDataSources = new HashMap<>();
        targetDataSources.put(DynamicRoutingDataSource.DataSourceType.PRIMARY, primary);
        targetDataSources.put(DynamicRoutingDataSource.DataSourceType.REPLICA, replica);

        routingDataSource.setTargetDataSources(targetDataSources);
        routingDataSource.setDefaultTargetDataSource(primary);
        return routingDataSource;
    }

    @Primary
    @Bean(name = "dataSource")
    public DataSource dataSource(@Qualifier("routingDataSource") DataSource routingDataSource) {
        // MANDATORY: Defers connection leasing until SQL statement execution
        return new LazyConnectionDataSourceProxy(routingDataSource);
    }
}
```

---

### C. Application Usage Pattern
```java
@Service
public class OrderService {

    private final OrderRepository orderRepository;

    public OrderService(OrderRepository orderRepository) {
        this.orderRepository = orderRepository;
    }

    // Automatically routed to PostgreSQL READ REPLICA
    @Transactional(readOnly = true)
    public OrderDetailsDto getOrder(Long orderId) {
        return orderRepository.findById(orderId)
            .map(OrderDetailsDto::fromEntity)
            .orElseThrow();
    }

    // Automatically routed to PostgreSQL PRIMARY MASTER
    @Transactional(readOnly = false)
    public Long createOrder(CreateOrderRequest req) {
        Order saved = orderRepository.save(new Order(req));
        return saved.getId();
    }
}
```

---

## 5. Replication Lag Handling (Read-Your-Own-Writes)
When a user updates their profile and immediately views the profile page:
- Update commits to Primary.
- Subsequent read routes to Replica.
- If physical replication has a **50ms lag**, the user sees their old profile data!
- *Defense Pattern*: For 2 seconds after any write operation, store a timestamp flag in user's Redis session. If flag is present, force routing of `@Transactional(readOnly = true)` to Primary!
