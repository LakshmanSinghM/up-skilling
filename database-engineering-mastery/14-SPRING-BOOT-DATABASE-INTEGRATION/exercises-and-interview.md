# Module 14: Spring Boot Database Integration — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Eliminating the N+1 Query in Spring Data JPA
Given this slow endpoint:
```java
@Transactional(readOnly = true)
public List<UserDto> getAllUsersWithRoles() {
    List<User> users = userRepository.findAll();
    return users.stream()
        .map(u -> new UserDto(u.getUsername(), u.getRoles().stream().map(Role::getName).toList()))
        .toList();
}
```
If there are 500 users, this code executes 501 SQL queries. Provide the exact Spring Data JPA repository method definition using `@EntityGraph` that executes this in exactly 1 SQL query.

#### Solution:
```java
@Repository
public interface UserRepository extends JpaRepository<User, Long> {

    @EntityGraph(attributePaths = {"roles"})
    @Query("SELECT u FROM User u")
    List<User> findAllUsersWithRolesEager();
}
```
*Result*: Spring Data JPA generates a single SQL `LEFT OUTER JOIN` fetching users and roles together. Total queries: **1**.

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why is `LazyConnectionDataSourceProxy` required when implementing `AbstractRoutingDataSource` in Spring Boot?
**Answer:**
Spring's `AbstractRoutingDataSource` determines which physical datasource to use (Primary vs. Replica) by inspecting thread-local state via `determineCurrentLookupKey()`.
However, by default, Spring's `DataSourceTransactionManager` and JPA transaction interceptors check out a physical `java.sql.Connection` from the datasource **before entering the `@Transactional` boundary**. At that early point, transaction synchronization has not yet completed, and `isCurrentTransactionReadOnly()` returns `false`. Consequently, every query routes to the Primary datasource.
Wrapping the routing datasource in `LazyConnectionDataSourceProxy` defers physical connection checkout until the application actually executes its first JDBC statement. At that time, transaction attributes are fully bound to the thread, allowing the router to inspect `readOnly` accurately and route traffic to the replica.

---

### Q2: Why should `spring.jpa.open-in-view` (OSIV) be strictly disabled (`false`) in production microservices?
**Answer:**
Open Session in View (OSIV) binds a Hibernate `EntityManager` and an underlying JDBC connection from HikariCP to the entire lifecycle of an HTTP request.
1. The physical database connection is checked out as soon as the HTTP request enters the Spring MVC filter and is held open while the controller executes, while the view renders JSON via Jackson, and until the HTTP response is fully written to the client.
2. If a client is on a slow network or if the controller makes an external REST/gRPC call, the database connection sits completely idle in memory, unavailable to other threads.
3. Under moderate concurrent traffic, this rapidly exhausts the HikariCP connection pool, throwing `Connection is not available, request timed out` exceptions. Disabling OSIV releases the connection immediately upon exiting the `@Transactional` service layer.
