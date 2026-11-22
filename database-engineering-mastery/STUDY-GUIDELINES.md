# Study Guidelines & Hardware Resource Constraints

This guide outlines the pedagogical methodology, laboratory standards, and resource allocations designed to ensure you master database systems smoothly on your current development machine.

---

## 💻 Hardware Constraints & Resource Budget

- **Host Environment:** Windows 11 64-bit
- **Processor:** Intel Core i5-1334U (10 Cores: 2 Performance, 8 Efficient, 12 Threads)
- **Host RAM:** 8.0 GB RAM
- **Dedicated RAM Budget for Docker/Databases:** Maximum **3.5 GB RAM** total across all running containers to ensure the host Windows OS remains responsive and smooth.

### Container Resource Limits Enforced in Docker Compose:
To prevent Out-Of-Memory (OOM) host lockups, every container in [`implementations/docker/docker-compose.yml`](./implementations/docker/docker-compose.yml) enforces strict CPU and memory limits:

| Container Service | Base Image | Memory Limit | Memory Reservation | Shared Memory (`shm_size`) | Port |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `postgres-primary` | `postgres:16-alpine` | `768 MB` | `256 MB` | `128 MB` | `5432` |
| `mysql-primary` | `mysql:8.4` (or `8.0-alpine`) | `768 MB` | `384 MB` | N/A | `3306` |
| `redis-cache` | `redis:7.2-alpine` | `256 MB` | `64 MB` | N/A | `6379` |
| `pgbouncer` | `edoburu/pgbouncer:v1.22.0` | `128 MB` | `32 MB` | N/A | `6432` |

> [!IMPORTANT]
> When testing multi-node replication (e.g., Primary + 2 Standbys), run the dedicated isolated replication compose file and shut down the primary instances to stay strictly within your 8 GB RAM envelope!

---

## 📚 Pedagogical Sequence for Every Concept

Every concept document in this repository follows a strict 22-part structure to ensure you learn theory, internal mechanics, actual implementation, performance profiles, and senior interview scenarios:

1. **Learning Objectives:** Clear outcomes expected from the module.
2. **Prerequisites:** What you need to know before starting.
3. **Beginner Explanation:** Conceptual explanation using everyday analogies.
4. **Technical Explanation:** Rigorous engineering definition and behavior.
5. **Internal Working:** What happens under the hood (memory, disk, locks, pages, buffers).
6. **Mermaid Diagrams:** Clear visual workflows, ER diagrams, or memory architectures.
7. **Real-World Examples:** Enterprise production use cases.
8. **PostgreSQL Implementation:** Complete, executable DDL, DML, and queries on PostgreSQL 16+.
9. **MySQL Implementation:** Complete, executable DDL, DML, and queries on MySQL 8.4 LTS / 8.0+.
10. **Java / Spring Boot Implementation:** Compilable Java 17+ code (Entities, Repositories, Services, HikariCP config).
11. **Expected Outputs:** Tabular outputs showing exact CLI/SQL execution results.
12. **Performance Considerations:** CPU, I/O, memory, and algorithmic complexity.
13. **Production Use Cases:** High-scale enterprise deployments (Fintech, E-commerce, SaaS).
14. **Common Mistakes:** Anti-patterns frequently seen in code reviews.
15. **Failure Scenarios:** Root causes of outages and corrupted states.
16. **Best Practices:** Industry-standard architectural conventions.
17. **Interview Questions:** Basic, intermediate, and senior-level interview questions.
18. **Exercises:** Hands-on challenges for the reader to solve.
19. **Solutions:** Production-ready reference solutions for the exercises.
20. **Key Takeaways:** Quick-recap bullet points for revision.
21. **Official References:** Direct links to PostgreSQL, MySQL, Spring, and RFC documentation.
22. **Related Topics:** Cross-links to connected modules in this repository.
