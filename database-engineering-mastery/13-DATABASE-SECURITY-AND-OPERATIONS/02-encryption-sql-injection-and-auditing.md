# 02. Encryption at Rest & Transit, SQL Injection & Audit Logging

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Implement end-to-end encryption across the three layers: **In-Transit (TLS 1.3)**, **At-Rest (TDE / LUKS)**, and **In-Use / Column-Level (AES-256-GCM)**.
- Deconstruct the physical wire-protocol mechanics of **Prepared Statements** and explain why they are mathematically immune to SQL injection.
- Configure enterprise audit logging using **`pgaudit`** for SOC 2 and GDPR compliance.
- Implement client-side envelope encryption in Java Spring Boot 3 for PII (Personally Identifiable Information).

---

## 2. The Three Layers of Database Encryption

```mermaid
flowchart TD
    subgraph Layer1["1. Encryption in Transit (TLS 1.3 / mTLS)"]
        App["Spring Boot Pod"] <== TLS 1.3 Encrypted Socket ==> DB["PostgreSQL / MySQL Server"]
    end

    subgraph Layer2["2. Encryption at Rest (TDE / Block Layer)"]
        DB --> Storage["Storage Controller\n(AES-XTS-256 / AWS EBS KMS / LUKS)"]
        Storage --> Disk[("Physical NVMe / SSD Hardware\n(Protects against stolen physical drives)")]
    end

    subgraph Layer3["3. Column-Level / Client-Side Encryption (PII)"]
        AppPlain["Plaintext SSN / Card Number"] --> EncEngine["Spring Boot Java AES-GCM (KMS Key)"]
        EncEngine --> AppCipher["Ciphertext: '7xK9...=='"]
        AppCipher --> DB
        Note over DB: Database DBA CANNOT see plaintext even with superuser access!
    end
```

---

## 3. Dissecting SQL Injection: AST Manipulation vs. Prepared Statements

### A. How SQL Injection Attacks Work
Suppose an application concatenates user input:
```sql
-- Vulnerable Java code: "SELECT * FROM users WHERE username = '" + userInput + "'"
-- Attacker input: admin' OR '1'='1' --
SELECT * FROM users WHERE username = 'admin' OR '1'='1' --';
```
The database parser builds an Abstract Syntax Tree (AST) where `'1'='1'` is treated as a valid boolean operator, returning all users and granting administrator bypass!

### B. Why Prepared Statements are 100% Immune
```mermaid
sequenceDiagram
    autonumber
    actor Client as Java Spring Boot (PreparedStatement)
    participant DB as Database Engine

    Client->>DB: Protocol Message: PARSE (SELECT * FROM users WHERE username = $1)
    DB->>DB: Compile AST, optimize query plan, determine types
    Note over DB: AST Structure is FROZEN and permanently compiled!
    
    Client->>DB: Protocol Message: BIND ($1 = "admin' OR '1'='1' --")
    DB->>DB: Treats $1 STRICTLY as a raw byte array literal!
    Client->>DB: Protocol Message: EXECUTE
    DB-->>Client: Returns 0 rows (No user has that literal string as username!)
```
Because the AST is constructed and compiled **before** the parameter value is bound, the input can **never** alter the query structure!

---

## 4. Client-Side Column Encryption in Spring Boot 3 (Hibernate Converter)

For compliance with GDPR and PCI-DSS, sensitive fields (credit cards, social security numbers) should be encrypted before reaching the database:

```java
package com.example.dbmastery.security.crypto;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.security.SecureRandom;
import java.util.Base64;

@Converter
public class PiiAesGcmConverter implements AttributeConverter<String, String> {

    private static final String ALGORITHM = "AES/GCM/NoPadding";
    private static final int TAG_LENGTH_BIT = 128;
    private static final int IV_LENGTH_BYTE = 12;
    // In production, fetch this key securely from AWS Secrets Manager or HashiCorp Vault!
    private static final byte[] SECRET_KEY = "12345678901234567890123456789012".getBytes();

    @Override
    public String convertToDatabaseColumn(String plaintext) {
        if (plaintext == null) return null;
        try {
            byte[] iv = new byte[IV_LENGTH_BYTE];
            SecureRandom.getInstanceStrong().nextBytes(iv);

            Cipher cipher = Cipher.getInstance(ALGORITHM);
            cipher.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(SECRET_KEY, "AES"), new GCMParameterSpec(TAG_LENGTH_BIT, iv));
            byte[] ciphertext = cipher.doFinal(plaintext.getBytes());

            byte[] combined = new byte[iv.length + ciphertext.length];
            System.arraycopy(iv, 0, combined, 0, iv.length);
            System.arraycopy(ciphertext, 0, combined, iv.length, ciphertext.length);
            return Base64.getEncoder().encodeToString(combined);
        } catch (Exception e) {
            throw new IllegalStateException("Encryption failure", e);
        }
    }

    @Override
    public String convertToEntityAttribute(String dbData) {
        if (dbData == null) return null;
        try {
            byte[] combined = Base64.getDecoder().decode(dbData);
            byte[] iv = new byte[IV_LENGTH_BYTE];
            System.arraycopy(combined, 0, iv, 0, iv.length);
            byte[] ciphertext = new byte[combined.length - IV_LENGTH_BYTE];
            System.arraycopy(combined, IV_LENGTH_BYTE, ciphertext, 0, ciphertext.length);

            Cipher cipher = Cipher.getInstance(ALGORITHM);
            cipher.init(Cipher.DECRYPT_MODE, new SecretKeySpec(SECRET_KEY, "AES"), new GCMParameterSpec(TAG_LENGTH_BIT, iv));
            return new String(cipher.doFinal(ciphertext));
        } catch (Exception e) {
            throw new IllegalStateException("Decryption failure", e);
        }
    }
}
```

### Usage on JPA Entity:
```java
@Entity
@Table(name = "customers")
public class Customer {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Convert(converter = PiiAesGcmConverter.class)
    @Column(name = "national_id_ssn", nullable = false)
    private String ssn;
}
```

---

## 5. Enterprise Audit Logging: `pgaudit`

To satisfy SOC 2 and ISO 27001 requirements, install `pgaudit` in PostgreSQL:

```ini
# postgresql.conf
shared_preload_libraries = 'pgaudit'
pgaudit.log = 'ddl, role, write' # Log all schema changes and data modifications
pgaudit.log_catalog = off
pgaudit.log_level = 'log'
```

### Audit Log Output:
```text
2026-03-24 10:14:02 UTC: AUDIT: SESSION,1,1,DDL,ALTER TABLE,,,ALTER TABLE users ADD COLUMN is_admin BOOLEAN;,<not logged>
2026-03-24 10:15:20 UTC: AUDIT: SESSION,2,1,WRITE,UPDATE,,,UPDATE accounts SET balance = 0 WHERE id = 101;,<not logged>
```
Log files are forwarded to AWS CloudWatch or Elasticsearch for tamper-proof compliance retention.
