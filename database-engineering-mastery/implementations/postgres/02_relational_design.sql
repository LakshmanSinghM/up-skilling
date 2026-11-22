-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 02 - RELATIONAL DESIGN (POSTGRESQL 16+)
-- ==============================================================================

-- Drop existing tables in reverse dependency order
DROP TABLE IF EXISTS enrollments;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS product_category_mappings;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS catalog_items;
DROP TABLE IF EXISTS order_line_items;
DROP TABLE IF EXISTS customer_orders;
DROP TABLE IF EXISTS staff_members;
DROP TABLE IF EXISTS department_units;
DROP TABLE IF EXISTS client_profiles;
DROP TABLE IF EXISTS client_accounts;

-- ------------------------------------------------------------------------------
-- 1. One-to-One (1:1) with Shared Primary Key Pattern (@MapsId)
-- ------------------------------------------------------------------------------
CREATE TABLE client_accounts (
    account_id BIGSERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE client_profiles (
    account_id BIGINT PRIMARY KEY, -- Shared PK and FK
    full_name VARCHAR(100) NOT NULL,
    phone_number VARCHAR(30),
    bio TEXT,
    CONSTRAINT fk_profile_account FOREIGN KEY (account_id)
        REFERENCES client_accounts (account_id)
        ON DELETE CASCADE ON UPDATE CASCADE
);

-- ------------------------------------------------------------------------------
-- 2. One-to-Many (1:N): Department -> Employees & Order -> Items
-- ------------------------------------------------------------------------------
CREATE TABLE department_units (
    dept_id BIGSERIAL PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL UNIQUE,
    budget NUMERIC(14, 2) NOT NULL DEFAULT 0.00 CHECK (budget >= 0.00)
);

CREATE TABLE staff_members (
    staff_id BIGSERIAL PRIMARY KEY,
    dept_id BIGINT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    salary NUMERIC(10, 2) NOT NULL CHECK (salary > 0),
    CONSTRAINT fk_staff_dept FOREIGN KEY (dept_id)
        REFERENCES department_units (dept_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX idx_staff_dept_id ON staff_members (dept_id);

CREATE TABLE customer_orders (
    order_id BIGSERIAL PRIMARY KEY,
    order_number VARCHAR(50) NOT NULL UNIQUE,
    total_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    placed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE order_line_items (
    item_id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL,
    sku VARCHAR(50) NOT NULL,
    price NUMERIC(10, 2) NOT NULL CHECK (price >= 0),
    quantity INT NOT NULL CHECK (quantity > 0),
    CONSTRAINT fk_line_items_order FOREIGN KEY (order_id)
        REFERENCES customer_orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX idx_line_items_order_id ON order_line_items (order_id);

-- ------------------------------------------------------------------------------
-- 3. Many-to-Many (M:N) with Associative Entity & The Two-Index Rule
-- ------------------------------------------------------------------------------
CREATE TABLE students (
    student_id BIGSERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    matriculation_no VARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE courses (
    course_id BIGSERIAL PRIMARY KEY,
    course_code VARCHAR(20) NOT NULL UNIQUE,
    title VARCHAR(150) NOT NULL
);

CREATE TABLE enrollments (
    student_id BIGINT NOT NULL,
    course_id BIGINT NOT NULL,
    enrolled_date DATE NOT NULL DEFAULT CURRENT_DATE,
    grade NUMERIC(3, 2) CHECK (grade >= 0.00 AND grade <= 4.00),
    PRIMARY KEY (student_id, course_id),
    CONSTRAINT fk_enr_student FOREIGN KEY (student_id) REFERENCES students (student_id) ON DELETE CASCADE,
    CONSTRAINT fk_enr_course FOREIGN KEY (course_id) REFERENCES courses (course_id) ON DELETE RESTRICT
);
-- Mandatory Reverse Index for course_id lookups
CREATE INDEX idx_enrollments_course_reverse ON enrollments (course_id);

-- ------------------------------------------------------------------------------
-- 4. Self-Referencing (Hierarchical) Adjacency List: Employee -> Manager
-- ------------------------------------------------------------------------------
CREATE TABLE corporate_hierarchy (
    emp_id BIGSERIAL PRIMARY KEY,
    manager_id BIGINT,
    emp_name VARCHAR(100) NOT NULL,
    role_title VARCHAR(100) NOT NULL,
    CONSTRAINT fk_hier_manager FOREIGN KEY (manager_id)
        REFERENCES corporate_hierarchy (emp_id)
        ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE INDEX idx_corporate_hierarchy_manager ON corporate_hierarchy (manager_id);

-- ------------------------------------------------------------------------------
-- Sample Data Ingestion & Validation
-- ------------------------------------------------------------------------------
INSERT INTO client_accounts (email, password_hash) VALUES ('ceo@enterprise.com', 'hash_secret_1');
INSERT INTO client_profiles (account_id, full_name, bio) VALUES (1, 'Eleanor Vance', 'Enterprise CEO');

INSERT INTO department_units (dept_name, budget) VALUES ('Engineering', 5000000.00);
INSERT INTO staff_members (dept_id, full_name, salary) VALUES (1, 'David Kim', 160000.00), (1, 'Alice Smith', 140000.00);

INSERT INTO corporate_hierarchy (emp_id, manager_id, emp_name, role_title)
VALUES 
    (1, NULL, 'Eleanor Vance', 'Chief Executive Officer'),
    (2, 1, 'Marcus Reed', 'VP of Engineering'),
    (3, 2, 'David Kim', 'Principal Architect'),
    (4, 3, 'Alice Smith', 'Senior Backend Engineer');

-- Recursive Hierarchy Query with Cycle Detection
WITH RECURSIVE org_chart AS (
    SELECT emp_id, manager_id, emp_name, role_title, 0 AS depth, ARRAY[emp_id] AS path
    FROM corporate_hierarchy
    WHERE manager_id IS NULL
    UNION ALL
    SELECT c.emp_id, c.manager_id, c.emp_name, c.role_title, o.depth + 1, o.path || c.emp_id
    FROM corporate_hierarchy c
    INNER JOIN org_chart o ON c.manager_id = o.emp_id
    WHERE NOT (c.emp_id = ANY(o.path))
)
SELECT depth, REPEAT('  ', depth) || emp_name AS org_structure, role_title
FROM org_chart
ORDER BY depth, emp_id;
