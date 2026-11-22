# 05. Self-Referencing & Hierarchical Relationships (Recursive Queries)

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Design self-referencing (unary) relationships where a table references its own primary key.
- Model standard enterprise hierarchies: `Employee -> Manager` (Organizational Structure) and `Category -> Parent Category` (E-Commerce Taxonomy).
- Formulate recursive queries using Common Table Expressions (`WITH RECURSIVE`) in PostgreSQL and MySQL 8.0+.
- Implement self-referencing entity mappings in Spring Data JPA and Hibernate.
- Implement cycle detection to prevent infinite query loops caused by corrupt cyclic data.

---

## 2. Prerequisites
- Completion of [`03-one-to-many-and-many-to-one.md`](./03-one-to-many-and-many-to-one.md).
- Basic understanding of tree and graph data structures (nodes, edges, cycles).

---

## 3. Real-World Domain Example: Employee $\rightarrow$ Manager

```mermaid
graph TD
    CEO["CEO: Eleanor Vance (ID: 1, manager_id: NULL)"]
    VP1["VP Tech: Marcus Reed (ID: 2, manager_id: 1)"]
    VP2["VP Sales: Sarah Connor (ID: 3, manager_id: 1)"]
    MGR["Lead Architect: David Kim (ID: 4, manager_id: 2)"]
    DEV1["Senior Dev: Alice Smith (ID: 5, manager_id: 4)"]
    DEV2["Dev: Bob Jones (ID: 6, manager_id: 4)"]

    CEO --> VP1
    CEO --> VP2
    VP1 --> MGR
    MGR --> DEV1
    MGR --> DEV2
```

---

## 4. Table Design: The Adjacency List Model
The simplest and most flexible pattern for hierarchical data is the **Adjacency List Model**, where each row contains a nullable `manager_id` referencing the `employee_id` in the same table:

```sql
CREATE TABLE corporate_employees (
    employee_id BIGSERIAL PRIMARY KEY,
    manager_id BIGINT, -- NULL indicates the root node (e.g., CEO)
    full_name VARCHAR(100) NOT NULL,
    job_title VARCHAR(100) NOT NULL,
    department VARCHAR(50) NOT NULL,
    
    CONSTRAINT fk_emp_manager FOREIGN KEY (manager_id)
        REFERENCES corporate_employees (employee_id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);

CREATE INDEX idx_corporate_employees_manager_id ON corporate_employees (manager_id);
```

---

## 5. Querying Hierarchies: Recursive Common Table Expressions (`WITH RECURSIVE`)

How do you find all employees who report (directly or indirectly) to `Marcus Reed` (VP Tech, ID 2) down the entire corporate tree?

```mermaid
sequenceDiagram
    autonumber
    participant CTE as WITH RECURSIVE org_tree
    participant Base as Anchor Member (Level 0)
    participant Rec as Recursive Member (Level N)
    participant DB as Table: corporate_employees

    CTE->>Base: 1. SELECT * WHERE employee_id = 2 (Marcus Reed)
    Base-->>CTE: [Marcus Reed, Level 0]
    
    CTE->>Rec: 2. JOIN on manager_id = 2
    Rec-->>CTE: [David Kim, Level 1]

    CTE->>Rec: 3. JOIN on manager_id = 4
    Rec-->>CTE: [Alice Smith, Level 2], [Bob Jones, Level 2]

    CTE->>Rec: 4. JOIN on manager_id IN (5, 6)
    Rec-->>CTE: [Empty result -> RECURSION TERMINATES]
```

### PostgreSQL 16+ & MySQL 8.4 LTS Recursive SQL:
```sql
WITH RECURSIVE management_hierarchy AS (
    -- 1. Anchor Member: The starting root/node
    SELECT 
        employee_id,
        manager_id,
        full_name,
        job_title,
        0 AS hierarchy_level,
        ARRAY[employee_id] AS path -- Cycle detection in Postgres
    FROM corporate_employees
    WHERE employee_id = 2 -- Marcus Reed
    
    UNION ALL
    
    -- 2. Recursive Member: Join parent CTE with child table
    SELECT 
        e.employee_id,
        e.manager_id,
        e.full_name,
        e.job_title,
        h.hierarchy_level + 1,
        h.path || e.employee_id
    FROM corporate_employees e
    INNER JOIN management_hierarchy h ON e.manager_id = h.employee_id
    -- Prevent infinite loops in case of corrupt cyclic references:
    WHERE NOT (e.employee_id = ANY(h.path))
)
SELECT 
    hierarchy_level,
    REPEAT('  ', hierarchy_level) || full_name AS organizational_chart,
    job_title
FROM management_hierarchy
ORDER BY hierarchy_level, employee_id;
```

---

## 6. Java / Spring Data JPA Self-Referencing Entity

```java
package com.upskill.database.design.selfref.entity;

import jakarta.persistence.*;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "corporate_employees")
public class CorporateEmployeeEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "employee_id")
    private Long employeeId;

    @Column(name = "full_name", nullable = false, length = 100)
    private String fullName;

    @Column(name = "job_title", nullable = false, length = 100)
    private String jobTitle;

    // Self-referencing Many-to-One: points to manager
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "manager_id")
    private CorporateEmployeeEntity manager;

    // Self-referencing One-to-Many: direct reports
    @OneToMany(mappedBy = "manager", fetch = FetchType.LAZY)
    private List<CorporateEmployeeEntity> directReports = new ArrayList<>();

    public CorporateEmployeeEntity() {}

    public Long getEmployeeId() { return employeeId; }
    public String getFullName() { return fullName; }
    public CorporateEmployeeEntity getManager() { return manager; }
    public void setManager(CorporateEmployeeEntity manager) { this.manager = manager; }
    public List<CorporateEmployeeEntity> getDirectReports() { return directReports; }
}
```

---

## 7. Common Pitfalls & Key Takeaways
1. **The Infinite Cycle Disaster:** If Alice reports to Bob, Bob reports to Charlie, and an admin mistakenly sets Charlie's manager to Alice, a standard recursive query runs infinitely until database memory exhausts. **Always include cycle detection guards (`path` array in Postgres or `CYCLE` clause).**
2. **Always Index `manager_id`:** Without an index on `manager_id`, each recursive join step executes a sequential table scan.
3. **Use `ON DELETE SET NULL` for Managers:** If a manager leaves the company, deleting their row should set their reports' `manager_id` to `NULL`, rather than cascading and accidentally deleting the entire department!
