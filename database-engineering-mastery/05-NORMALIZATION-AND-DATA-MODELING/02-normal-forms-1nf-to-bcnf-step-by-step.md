# 02. Normal Forms (1NF through BCNF): Step-by-Step Practical Decomposition

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Decompose an unnormalized relation step-by-step through 1NF, 2NF, 3NF, and BCNF.
- Eliminate comma-separated lists and multi-valued repeating groups (1NF).
- Eliminate partial dependencies on composite keys (2NF).
- Eliminate transitive dependencies between non-key attributes (3NF).
- Identify and resolve BCNF violations where a determinant is not a candidate key.

---

## 2. Step-by-Step Normalization Walkthrough

```mermaid
flowchart TD
    UNF["Unnormalized Table (0NF)\n[Order with comma-separated items and customer data]"] --> Step1["Step 1: Enforce 1NF\n(Eliminate repeating groups, ensure atomic values, define PK)"]
    Step1 --> N1["First Normal Form (1NF)\nPK: (order_id, item_sku)"]
    
    Step2["Step 2: Enforce 2NF\n(Remove partial dependencies on order_id alone)"] --> N2["Second Normal Form (2NF)\nSplit into: orders & order_items"]
    N1 --> Step2
    
    Step3["Step 3: Enforce 3NF\n(Remove transitive dependency: customer_id -> customer_city)"] --> N3["Third Normal Form (3NF)\nSplit into: customers, orders, order_items"]
    N2 --> Step3
    
    Step4["Step 4: Enforce BCNF\n(Ensure every determinant is a Candidate Key)"] --> BCNF["Boyce-Codd Normal Form (BCNF)\nOptimal Relational Integrity!"]
    N3 --> Step4

    style UNF fill:#ffebee,stroke:#c62828,stroke-width:2px
    style N1 fill:#fff3e0,stroke:#f57c00,stroke-width:2px
    style N2 fill:#fffde7,stroke:#fbc02d,stroke-width:2px
    style N3 fill:#e8f5e9,stroke:#388e3c,stroke-width:2px
    style BCNF fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
```

### The Decomposition Example:
- **0NF (Raw Flat Spreadsheet):**
  `order_id | customer_name | customer_city | items_purchased | total`
  *(Contains repeating comma-separated lists: `"Laptop, Mouse, Keyboard"`)*
- **1NF (Atomic Columns & Primary Key):**
  Each row contains exactly one atomic item. Composite PK: `{order_id, item_sku}`.
  *Problem:* `customer_name` and `order_date` depend only on `order_id`, not on `item_sku` (**Partial Dependency**)!
- **2NF (Eliminate Partial Dependencies):**
  Split into two tables:
  1. `orders(order_id, customer_id, customer_name, customer_city, order_date)`
  2. `order_items(order_id, item_sku, unit_price, quantity)`
  *Problem:* `customer_id -> customer_city` is a transitive dependency!
- **3NF (Eliminate Transitive Dependencies):**
  Split `orders` into `customers` and `orders`:
  1. `customers(customer_id, customer_name, customer_city)`
  2. `orders(order_id, customer_id, order_date)`
  3. `order_items(order_id, item_sku, unit_price, quantity)`

---

## 3. The Classic Normalization Rhyme
> **"Every non-key attribute must provide a fact about the key, the whole key (2NF), and nothing but the key (3NF), so help me Codd."**
