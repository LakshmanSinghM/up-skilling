# 04. Many-to-Many (M:N) Relationships & Junction Tables

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain why relational databases cannot model Many-to-Many relationships directly and must decompose them into two 1:N relationships via a **Junction Table**.
- Differentiate between a **Pure Junction Table** and an **Associative Entity** with domain attributes.
- Design composite primary keys vs. surrogate primary keys for junction tables.
- Formulate the **Two-Index Rule** for junction tables (why the reverse index is mandatory to avoid table scans).
- Implement enterprise M:N mappings across PostgreSQL, MySQL, and Spring Boot (why JPA `@ManyToMany` should be avoided in favor of an explicit Entity).

---

## 2. Prerequisites
- Completion of [`01-keys-and-constraints.md`](./01-keys-and-constraints.md) and [`03-one-to-many-and-many-to-one.md`](./03-one-to-many-and-many-to-one.md).
- Basic understanding of composite indexes and B+Tree prefix matching.

---

## 3. Real-World Domain Examples
1. **Students $\leftrightarrow$ Courses:** A student enrolls in many courses; a course contains many students.
2. **Products $\leftrightarrow$ Categories:** An e-commerce product belongs to multiple categories ("Electronics", "Office"); a category holds thousands of products.

```mermaid
erDiagram
    STUDENT ||--o{ ENROLLMENT : has
    COURSE ||--o{ ENROLLMENT : contains
    PRODUCT ||--o{ PRODUCT_CATEGORY : mapped
    CATEGORY ||--o{ PRODUCT_CATEGORY : contains

    STUDENT {
        bigint student_id PK
        string full_name
    }
    COURSE {
        bigint course_id PK
        string course_code
    }
    ENROLLMENT {
        bigint student_id PK, FK
        bigint course_id PK, FK
        date enrolled_at
        decimal final_grade
    }
```

---

## 4. Pure Junction Table vs. Associative Entity

### 4.1 Pure Junction Table (No Payload)
Stores only the two foreign keys. Used when the relationship itself has zero business attributes:
```sql
CREATE TABLE product_categories (
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    category_id BIGINT NOT NULL REFERENCES categories(category_id) ON DELETE CASCADE,
    PRIMARY KEY (product_id, category_id)
);
```

### 4.2 Associative Entity (With Payload)
In 90% of real-world enterprise applications, a relationship eventually requires attributes: *When did the student enroll? What grade did they receive? What is the display sort order of the category?*
An **Associative Entity** treats the relationship as a first-class business entity with payload attributes (`enrolled_at`, `grade`, `status`).

---

## 5. The Critical "Two-Index Rule" for Junction Tables

```mermaid
flowchart TD
    subgraph JunctionTable["Table: enrollments (PK: student_id, course_id)"]
        CompositePK["Composite Primary Key Index:\n(student_id, course_id)"]
        ReverseIndex["Explicit Secondary Reverse Index:\n(course_id, student_id)"]
    end

    Q1["Query: Find all courses for Student #42\nWHERE student_id = 42"] -->|Matches Leftmost Prefix| CompositePK
    Q2["Query: Find all students in Course #88\nWHERE course_id = 88"] -->|Cannot use Composite PK!\nRequires Reverse Index!| ReverseIndex
```

### Why is the Reverse Index Mandatory?
- The composite primary key index `(student_id, course_id)` is sorted primarily by `student_id`.
- If you execute: `SELECT * FROM enrollments WHERE course_id = 88;`
- Because `course_id` is the **second** column in the composite index, the B+Tree **cannot perform an index seek** (violating the Leftmost Prefix Rule).
- **Without a reverse index on `(course_id)`, the database must perform a Full Table Sequential Scan!**
- **Production Standard:** Always create a secondary index on the second foreign key:
  `CREATE INDEX idx_enrollments_course ON enrollments (course_id);`

---

## 6. PostgreSQL Implementation (v16+)

```sql
CREATE TABLE students (
    student_id BIGSERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE
);

CREATE TABLE courses (
    course_id BIGSERIAL PRIMARY KEY,
    course_code VARCHAR(20) NOT NULL UNIQUE,
    title VARCHAR(150) NOT NULL
);

-- Associative Entity with Composite Primary Key
CREATE TABLE enrollments (
    student_id BIGINT NOT NULL,
    course_id BIGINT NOT NULL,
    enrolled_at DATE NOT NULL DEFAULT CURRENT_DATE,
    final_grade NUMERIC(3, 2) CHECK (final_grade >= 0.00 AND final_grade <= 4.00),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    
    PRIMARY KEY (student_id, course_id),
    CONSTRAINT fk_enroll_student FOREIGN KEY (student_id) REFERENCES students (student_id) ON DELETE CASCADE,
    CONSTRAINT fk_enroll_course FOREIGN KEY (course_id) REFERENCES courses (course_id) ON DELETE RESTRICT
);

-- THE MANDATORY REVERSE INDEX
CREATE INDEX idx_enrollments_course_id ON enrollments (course_id);

-- Sample Data
INSERT INTO students (full_name, email) VALUES ('Alice Smith', 'alice@uni.edu'), ('Bob Jones', 'bob@uni.edu');
INSERT INTO courses (course_code, title) VALUES ('CS101', 'Intro to Computer Science'), ('CS301', 'Distributed Systems');

INSERT INTO enrollments (student_id, course_id, final_grade) VALUES (1, 1, 3.85), (1, 2, 4.00), (2, 1, 3.50);

-- Query: Fetch all students enrolled in CS101 with their grades
SELECT 
    c.course_code,
    c.title,
    s.full_name,
    e.final_grade,
    e.enrolled_at
FROM courses c
INNER JOIN enrollments e ON c.course_id = e.course_id
INNER JOIN students s ON e.student_id = s.student_id
WHERE c.course_code = 'CS101';
```

---

## 7. MySQL Implementation (v8.4 LTS / v8.0)

```sql
CREATE DATABASE IF NOT EXISTS university_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE university_db;

CREATE TABLE students (
    student_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE courses (
    course_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    course_code VARCHAR(20) NOT NULL UNIQUE,
    title VARCHAR(150) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE enrollments (
    student_id BIGINT NOT NULL,
    course_id BIGINT NOT NULL,
    enrolled_at DATE NOT NULL,
    final_grade DECIMAL(3, 2),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    
    PRIMARY KEY (student_id, course_id),
    CONSTRAINT fk_enroll_student FOREIGN KEY (student_id) REFERENCES students (student_id) ON DELETE CASCADE,
    CONSTRAINT fk_enroll_course FOREIGN KEY (course_id) REFERENCES courses (course_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE INDEX idx_enrollments_course_id ON enrollments (course_id);

INSERT INTO students (full_name, email) VALUES ('Alice Smith', 'alice@uni.edu'), ('Bob Jones', 'bob@uni.edu');
INSERT INTO courses (course_code, title) VALUES ('CS101', 'Intro to Computer Science'), ('CS301', 'Distributed Systems');

INSERT INTO enrollments (student_id, course_id, enrolled_at, final_grade) 
VALUES (1, 1, '2024-09-01', 3.85), (1, 2, '2024-09-01', 4.00), (2, 1, '2024-09-01', 3.50);

SELECT 
    c.course_code,
    c.title,
    s.full_name,
    e.final_grade,
    e.enrolled_at
FROM courses c
INNER JOIN enrollments e ON c.course_id = e.course_id
INNER JOIN students s ON e.student_id = s.student_id
WHERE c.course_code = 'CS101';
```

---

## 8. Java / Spring Boot Implementation: Why Avoid JPA `@ManyToMany`

### The Architectural Problem with `@ManyToMany` in JPA:
When using naive JPA `@ManyToMany`:
1. You **cannot add payload columns** (`enrolled_at`, `status`) to the relationship without refactoring the entire model later.
2. Removing a single element from an un-indexed collection forces Hibernate to execute:
   `DELETE FROM enrollments WHERE student_id = ?;` followed by re-inserting all remaining rows!

### The Production Pattern: Explicit Associative Entity with `@EmbeddedId`
```java
package com.upskill.database.design.manytomany.entity;

import jakarta.persistence.*;
import java.io.Serializable;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Objects;

@Embeddable
public class EnrollmentId implements Serializable {
    @Column(name = "student_id")
    private Long studentId;

    @Column(name = "course_id")
    private Long courseId;

    public EnrollmentId() {}
    public EnrollmentId(Long studentId, Long courseId) {
        this.studentId = studentId;
        this.courseId = courseId;
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (!(o instanceof EnrollmentId that)) return false;
        return Objects.equals(studentId, that.studentId) && Objects.equals(courseId, that.courseId);
    }

    @Override
    public int hashCode() { return Objects.hash(studentId, courseId); }
}
```

```java
package com.upskill.database.design.manytomany.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.LocalDate;

@Entity
@Table(name = "enrollments")
public class EnrollmentEntity {

    @EmbeddedId
    private EnrollmentId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @MapsId("studentId")
    @JoinColumn(name = "student_id")
    private StudentEntity student;

    @ManyToOne(fetch = FetchType.LAZY)
    @MapsId("courseId")
    @JoinColumn(name = "course_id")
    private CourseEntity course;

    @Column(name = "enrolled_at", nullable = false)
    private LocalDate enrolledAt = LocalDate.now();

    @Column(name = "final_grade", precision = 3, scale = 2)
    private BigDecimal finalGrade;

    @Column(name = "status", nullable = false)
    private String status = "ACTIVE";

    public EnrollmentEntity() {}

    public EnrollmentEntity(StudentEntity student, CourseEntity course) {
        this.student = student;
        this.course = course;
        this.id = new EnrollmentId(student.getStudentId(), course.getCourseId());
    }
}
```

---

## 9. Key Takeaways & Best Practices
- [x] Always decompose Many-to-Many relationships into two One-to-Many relationships via a junction table.
- [x] Always enforce the **Two-Index Rule**: Primary Key on `(A_id, B_id)` and secondary index on `(B_id)`.
- [x] In Spring Boot, model junction tables with an explicit entity (`@EmbeddedId` / `@MapsId`) rather than JPA `@ManyToMany`.
