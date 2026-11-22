# Lightweight Development Docker Environment

This directory contains the production-aligned, resource-constrained **Docker Compose** environment tailored specifically for development machines with **8 GB RAM** (e.g., Windows 11 on Intel Core i5).

---

## 🚀 Quick Start Guide

### 1. Start Core Database Instances (PostgreSQL 16 + MySQL 8.4)
```bash
docker compose up -d postgres mysql
```

### 2. Verify Container Health & Resource Usage
```bash
docker compose ps
docker stats --no-stream
```

### 3. Connect via Native Command Line
- **PostgreSQL 16:**
  ```bash
  docker compose exec postgres psql -U postgres -d fundamentals_db
  ```
- **MySQL 8.4 LTS:**
  ```bash
  docker compose exec mysql mysql -u root -p'rootpassword' fundamentals_db
  ```
- **Redis 7.2:**
  ```bash
  docker compose exec redis redis-cli
  ```

### 4. Stop Containers Safely
```bash
docker compose down
```

---

## 🛡️ Resource Allocation Matrix

| Service | Container Name | Image | Port | Memory Limit | Memory Reservation |
| :--- | :--- | :--- | :---: | :---: | :---: |
| `postgres` | `db-postgres-primary` | `postgres:16-alpine` | `5432` | `512 MB` | `256 MB` |
| `mysql` | `db-mysql-primary` | `mysql:8.4` | `3306` | `640 MB` | `384 MB` |
| `redis` | `db-redis-cache` | `redis:7.2-alpine` | `6379` | `128 MB` | `64 MB` |
| `pgbouncer` | `db-pgbouncer` | `edoburu/pgbouncer:v1.22.0` | `6432` | `128 MB` | `32 MB` |

Total maximum RAM footprint across all active services: **$\le 1.4$ GB**, leaving over **6.5 GB RAM** free for Windows 11, IntelliJ IDEA / VS Code, and browser operations.
