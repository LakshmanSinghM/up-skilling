# 03. One-to-Many (1:N) & Many-to-One (N:1) Relationships

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Formulate the fundamental rule of relational design: Why the Foreign Key **always resides on the "Many" side**.
- Model and implement enterprise 1:N relationships across three realistic domains:
  1. `Department -> Employees` (Standard Organizational Hierarchy)
  2. `Order -> Order Items` (Strict Compositional Lifecycle)
  3. `Customer -> Addresses` (Multi-Address Shipping & Billing)
- Eliminate the N+1 query problem using `JOIN FETCH` and `@BatchSize`.
- Avoid the Hibernate `MultipleBagFetchException` when fetching multiple collections.
- Measure the catastrophic performance cost of unindexed foreign key columns in PostgreSQL and MySQL.

---

## 2. Prerequisites
- Completion of [`01-keys-and-constraints.md`](./01-keys-and-constraints.md) and [`02-one-to-one-relationships.md`](./02-one-to-one-relationships.md).
- Understanding of inner/outer joins and Hibernate entity mappings.

---

## 3. Real-World Domain Examples & ER Diagrams

```mermaid
erDiagram
    DEPARTMENT ||--o{ EMPLOYEE : employs
    ORDER ||--|{ ORDER_ITEM : contains
    CUSTOMER ||--o{ ADDRESS : has

    DEPARTMENT {
        bigint department_id PK
        string department_name
        string cost_center_code
    }
    EMPLOYEE {
        bigint employee_id PK
        bigint department_id FK
        string full_name
        decimal salary
    }
    ORDER {
        bigint order_id PK
        string order_number
        decimal total_amount
    }
    ORDER_ITEM {
        bigint item_id PK
        bigint order_id FK
        string product_sku
        int quantity
        decimal unit_price
    }
    CUSTOMER {
        bigint customer_id PK
        string email
    }
    ADDRESS {
        bigint address_id PK
        bigint customer_id FK
        string address_type
        string street_line
    }
```

---

## 4. The Golden Rule of Foreign Key Placement
A fundamental tenet of relational database architecture:
> **In a 1:N relationship, the Foreign Key column MUST always be placed in the child table (the "Many" side).**

If you tried to place the Foreign Key in the `Department` table, a department with 500 employees would require an array or comma-separated string of 500 IDs, violating **First Normal Form (1NF)** and destroying relational indexing!

---

## 5. PostgreSQL Implementation (v16+)

```sql
-- 1. Department -> Employees
CREATE TABLE departments (
    department_id BIGSERIAL PRIMARY KEY,
    department_name VARCHAR(100) NOT NULL,
    cost_center_code VARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE employees (
    employee_id BIGSERIAL PRIMARY KEY,
    department_id BIGINT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    salary NUMERIC(10, 2) NOT NULL CHECK (salary > 0),
    hired_at DATE NOT NULL DEFAULT CURRENT_DATE,
    
    CONSTRAINT fk_emp_department FOREIGN KEY (department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

-- MANDATORY INDEX: Foreign key column MUST be indexed in PostgreSQL!
CREATE INDEX idx_employees_department_id ON employees (department_id);

-- 2. Order -> Order Items (Composition: ON DELETE CASCADE)
CREATE TABLE orders (
    order_id BIGSERIAL PRIMARY KEY,
    order_number VARCHAR(50) NOT NULL UNIQUE,
    total_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE order_items (
    item_id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL,
    product_sku VARCHAR(50) NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0),
    quantity INT NOT NULL CHECK (quantity > 0),
    
    CONSTRAINT fk_items_order FOREIGN KEY (order_id)
        REFERENCES orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX idx_order_items_order_id ON order_items (order_id);

-- 3. Customer -> Addresses
CREATE TABLE customers (
    customer_id BIGSERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE
);

CREATE TABLE customer_addresses (
    address_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    address_type VARCHAR(20) NOT NULL, -- 'SHIPPING', 'BILLING'
    street_line VARCHAR(255) NOT NULL,
    city VARCHAR(100) NOT NULL,
    postal_code VARCHAR(20) NOT NULL,
    
    CONSTRAINT fk_address_customer FOREIGN KEY (customer_id)
        REFERENCES customers (customer_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_address_type CHECK (address_type IN ('SHIPPING', 'BILLING', 'OFFICE'))
);

CREATE INDEX idx_customer_addresses_customer_id ON customer_addresses (customer_id);

-- Sample Data Insert
INSERT INTO departments (department_name, cost_center_code)
VALUES ('Engineering', 'CC-ENG-01'), ('Finance', 'CC-FIN-01');

INSERT INTO employees (department_id, full_name, email, salary)
VALUES 
    (1, 'Alice Smith', 'alice@corp.com', 125000.00),
    (1, 'Bob Jones', 'bob@corp.com', 110000.00),
    (2, 'Charlie Brown', 'charlie@corp.com', 95000.00);

-- Relational aggregation query
SELECT 
    d.department_name,
    COUNT(e.employee_id) AS total_employees,
    AVG(e.salary)::NUMERIC(10, 2) AS average_salary
FROM departments d
LEFT JOIN employees e ON d.department_id = e.department_id
GROUP BY d.department_id, d.department_name;
```

---

## 6. MySQL Implementation (v8.4 LTS / v8.0)

```sql
CREATE DATABASE IF NOT EXISTS enterprise_org CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE enterprise_org;

CREATE TABLE departments (
    department_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    department_name VARCHAR(100) NOT NULL,
    cost_center_code VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE employees (
    employee_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    department_id BIGINT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    salary DECIMAL(10, 2) NOT NULL,
    hired_at DATE NOT NULL,
    
    CONSTRAINT fk_emp_department FOREIGN KEY (department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_salary CHECK (salary > 0)
) ENGINE=InnoDB;

-- Note: MySQL InnoDB automatically generates an index for foreign keys,
-- but creating idx_employees_department_id explicitly is best practice for clarity.

INSERT INTO departments (department_name, cost_center_code)
VALUES ('Engineering', 'CC-ENG-01'), ('Finance', 'CC-FIN-01');

INSERT INTO employees (department_id, full_name, email, salary, hired_at)
VALUES 
    (1, 'Alice Smith', 'alice@corp.com', 125000.00, '2024-01-15'),
    (1, 'Bob Jones', 'bob@corp.com', 110000.00, '2024-03-01'),
    (2, 'Charlie Brown', 'charlie@corp.com', 95000.00, '2023-11-20');

SELECT 
    d.department_name,
    COUNT(e.employee_id) AS total_employees,
    CAST(AVG(e.salary) AS DECIMAL(10, 2)) AS average_salary
FROM departments d
LEFT JOIN employees e ON d.department_id = e.department_id
GROUP BY d.department_id, d.department_name;
```

---

## 7. Java / Spring Data JPA & Hibernate 6 Implementation

```java
package com.upskill.database.design.onetomany.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "departments")
public class DepartmentEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "department_id")
    private Long departmentId;

    @Column(name = "department_name", nullable = false, length = 100)
    private String departmentName;

    @Column(name = "cost_center_code", nullable = false, unique = true, length = 30)
    private String costCenterCode;

    // Inverse side of the bidirectional 1:N relationship
    @OneToMany(mappedBy = "department", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<EmployeeEntity> employees = new ArrayList<>();

    public DepartmentEntity() {}

    // Helper method to keep bidirectional links synchronized in memory!
    public void addEmployee(EmployeeEntity employee) {
        employees.add(employee);
        employee.setDepartment(this);
    }

    public void removeEmployee(EmployeeEntity employee) {
        employees.remove(employee);
        employee.setDepartment(null);
    }

    public Long getDepartmentId() { return departmentId; }
    public String getDepartmentName() { return departmentName; }
    public List<EmployeeEntity> getEmployees() { return employees; }
}
```

```java
package com.upskill.database.design.onetomany.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;

@Entity
@Table(name = "employees")
public class EmployeeEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "employee_id")
    private Long employeeId;

    // OWNING SIDE: The side with the @JoinColumn is the owning side!
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "department_id", nullable = false)
    private DepartmentEntity department;

    @Column(name = "full_name", nullable = false, length = 100)
    private String fullName;

    @Column(name = "email", nullable = false, unique = true)
    private String email;

    @Column(name = "salary", nullable = false, precision = 10, scale = 2)
    private BigDecimal salary;

    public EmployeeEntity() {}

    public Long getEmployeeId() { return employeeId; }
    public DepartmentEntity getDepartment() { return department; }
    public void setDepartment(DepartmentEntity department) { this.department = department; }
    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }
    public BigDecimal getSalary() { return salary; }
    public void setSalary(BigDecimal salary) { this.salary = salary; }
}
```

---

## 8. Performance Traps: The Multiple Bag Fetch Exception & Cartesians

### Trap 1: The JPA Cartesian Product Explosion
If an `Order` has two `@OneToMany` relationships:
```java
@OneToMany(fetch = FetchType.EAGER) private List<OrderItem> items;
@OneToMany(fetch = FetchType.EAGER) private List<OrderPromotion> promotions;
```
If an order has 20 items and 5 promotions, a single join produces $20 \times 5 = 100\text{ duplicate result rows}$! Hibernate throws `MultipleBagFetchException` or consumes immense heap memory.
**The Solution:**
- Keep all collections `FetchType.LAZY`.
- Fetch collections sequentially or use Hibernate's `@BatchSize(size = 50)` on the collection:
  ```java
  @BatchSize(size = 50)
  @OneToMany(mappedBy = "department")
  private List<EmployeeEntity> employees;
  ```

---

## 9. Key Takeaways & Best Practices
- [x] Foreign key columns always go in the "Many" table.
- [x] Always create a secondary index on the Foreign Key column (`CREATE INDEX idx_... ON child(parent_id)`).
- [x] Always synchronize bidirectional Java references using synchronization helper methods (`addEmployee()`).
- [x] Use `FetchType.LAZY` on `@ManyToOne` and `@OneToMany` to prevent silent EAGER joins.
