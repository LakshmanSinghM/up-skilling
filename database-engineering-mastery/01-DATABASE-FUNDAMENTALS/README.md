# Module 01: Database Fundamentals

Welcome to **Module 01: Database Fundamentals**. This module establishes the core foundations of database engineering, explaining data storage, DBMS vs RDBMS, relational theory, schemas, SQL command taxonomy, and client-server connection lifecycles.

---

## 📑 Module Curriculum & Detailed Documents

1. [`01-data-database-dbms.md`](./01-data-database-dbms.md)
   - What is data? Raw data vs Information.
   - What is a database? File systems vs Databases.
   - What is a DBMS? The role of the Database Management System.
   - DBMS vs RDBMS: Theoretical & practical comparisons.
2. [`02-relational-model-tables-schemas-instances.md`](./02-relational-model-tables-schemas-instances.md)
   - The Relational Database Model (E.F. Codd's foundation).
   - Tables, Rows (Tuples), and Columns (Attributes).
   - Database Schemas vs Database Instances.
   - Database Architecture (Transport, Query Engine, Storage Engine).
3. [`03-sql-categories-datatypes-constraints.md`](./03-sql-categories-datatypes-constraints.md)
   - Structured Query Language (SQL) origins & standards.
   - SQL Command Categories: DDL, DML, DQL, DCL, TCL.
   - Fundamental Data Types (PostgreSQL vs MySQL mapping).
   - The semantics of `NULL` (Three-Valued Logic: True, False, Unknown).
   - `DEFAULT` values and Declarative Constraints (`PRIMARY KEY`, `NOT NULL`, `UNIQUE`, `CHECK`, `FOREIGN KEY`).
4. [`04-database-engines-client-server-connections.md`](./04-database-engines-client-server-connections.md)
   - Database Storage Engines (Pluggable engines, InnoDB vs Postgres Heap).
   - Client-Server Architecture over TCP/IP sockets.
   - Connection lifecycle, handshakes, memory overhead per connection.
   - Connection pooling fundamentals (HikariCP, PgBouncer, ProxySQL).
5. [`exercises-and-interview.md`](./exercises-and-interview.md)
   - Hands-on exercises and practical challenges.
   - Complete reference solutions.
   - 20 senior interview questions with detailed architectural answers.

---

## 🛠️ Executable Implementations
- PostgreSQL SQL scripts: [`../implementations/postgres/01_fundamentals.sql`](../implementations/postgres/01_fundamentals.sql)
- MySQL SQL scripts: [`../implementations/mysql/01_fundamentals.sql`](../implementations/mysql/01_fundamentals.sql)
- Docker Compose Environment: [`../implementations/docker/docker-compose.yml`](../implementations/docker/docker-compose.yml)
