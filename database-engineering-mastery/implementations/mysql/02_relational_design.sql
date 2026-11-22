-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 02 - RELATIONAL DESIGN (MYSQL 8.4 LTS / 8.0)
-- ==============================================================================

CREATE DATABASE IF NOT EXISTS relational_design_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE relational_design_db;

DROP TABLE IF EXISTS enrollments;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS order_line_items;
DROP TABLE IF EXISTS customer_orders;
DROP TABLE IF EXISTS staff_members;
DROP TABLE IF EXISTS department_units;
DROP TABLE IF EXISTS client_profiles;
DROP TABLE IF EXISTS client_accounts;
DROP TABLE IF EXISTS corporate_hierarchy;

-- ------------------------------------------------------------------------------
-- 1. One-to-One (1:1) Shared Primary Key Pattern
-- ------------------------------------------------------------------------------
CREATE TABLE client_accounts (
    account_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE client_profiles (
    account_id BIGINT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone_number VARCHAR(30),
    bio TEXT,
    CONSTRAINT fk_profile_account FOREIGN KEY (account_id)
        REFERENCES client_accounts (account_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------------------------
-- 2. One-to-Many (1:N): Department -> Employees & Order -> Items
-- ------------------------------------------------------------------------------
CREATE TABLE department_units (
    dept_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL UNIQUE,
    budget DECIMAL(14, 2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB;

CREATE TABLE staff_members (
    staff_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    dept_id BIGINT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    salary DECIMAL(10, 2) NOT NULL,
    CONSTRAINT fk_staff_dept FOREIGN KEY (dept_id)
        REFERENCES department_units (dept_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_staff_salary CHECK (salary > 0)
) ENGINE=InnoDB;

CREATE TABLE customer_orders (
    order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_number VARCHAR(50) NOT NULL UNIQUE,
    total_amount DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    placed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE order_line_items (
    item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id BIGINT NOT NULL,
    sku VARCHAR(50) NOT NULL,
    price DECIMAL(10, 2) NOT NULL,
    quantity INT NOT NULL,
    CONSTRAINT fk_line_items_order FOREIGN KEY (order_id)
        REFERENCES customer_orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_item_price CHECK (price >= 0),
    CONSTRAINT chk_item_quantity CHECK (quantity > 0)
) ENGINE=InnoDB;

-- ------------------------------------------------------------------------------
-- 3. Many-to-Many (M:N) with Associative Entity & The Two-Index Rule
-- ------------------------------------------------------------------------------
CREATE TABLE students (
    student_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    matriculation_no VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE courses (
    course_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    course_code VARCHAR(20) NOT NULL UNIQUE,
    title VARCHAR(150) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE enrollments (
    student_id BIGINT NOT NULL,
    course_id BIGINT NOT NULL,
    enrolled_date DATE NOT NULL,
    grade DECIMAL(3, 2),
    PRIMARY KEY (student_id, course_id),
    CONSTRAINT fk_enr_student FOREIGN KEY (student_id) REFERENCES students (student_id) ON DELETE CASCADE,
    CONSTRAINT fk_enr_course FOREIGN KEY (course_id) REFERENCES courses (course_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE INDEX idx_enrollments_course_reverse ON enrollments (course_id);

-- ------------------------------------------------------------------------------
-- 4. Self-Referencing (Hierarchical) Adjacency List: Employee -> Manager
-- ------------------------------------------------------------------------------
CREATE TABLE corporate_hierarchy (
    emp_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    manager_id BIGINT,
    emp_name VARCHAR(100) NOT NULL,
    role_title VARCHAR(100) NOT NULL,
    CONSTRAINT fk_hier_manager FOREIGN KEY (manager_id)
        REFERENCES corporate_hierarchy (emp_id)
        ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;
CREATE INDEX idx_corporate_hierarchy_manager ON corporate_hierarchy (manager_id);

-- ------------------------------------------------------------------------------
-- Sample Data Ingestion & Recursive CTE
-- ------------------------------------------------------------------------------
INSERT INTO corporate_hierarchy (emp_id, manager_id, emp_name, role_title)
VALUES 
    (1, NULL, 'Eleanor Vance', 'Chief Executive Officer'),
    (2, 1, 'Marcus Reed', 'VP of Engineering'),
    (3, 2, 'David Kim', 'Principal Architect'),
    (4, 3, 'Alice Smith', 'Senior Backend Engineer');

WITH RECURSIVE org_chart AS (
    SELECT emp_id, manager_id, emp_name, role_title, 0 AS depth
    FROM corporate_hierarchy
    WHERE manager_id IS NULL
    UNION ALL
    SELECT c.emp_id, c.manager_id, c.emp_name, c.role_title, o.depth + 1
    FROM corporate_hierarchy c
    INNER JOIN org_chart o ON c.manager_id = o.emp_id
)
SELECT depth, CONCAT(REPEAT('  ', depth), emp_name) AS org_structure, role_title
FROM org_chart
ORDER BY depth, emp_id;
