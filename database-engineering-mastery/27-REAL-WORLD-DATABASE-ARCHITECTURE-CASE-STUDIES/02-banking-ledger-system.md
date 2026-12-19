# Case Study 02: Core Banking Ledger Transaction System

## 1. Requirements & Guarantees
- **Core Invariant:** Double-entry bookkeeping — every transfer creates balanced debit (`-amount`) and credit (`+amount`) ledger entries; `SUM(entries)` for any transaction ID must equal `0`.
- **Consistency:** Zero lost updates, zero phantom overdrafts, immutable append-only audit trail (`UPDATE` and `DELETE` on `ledger_entries` prohibited).
- **Idempotency:** Network retries must never double-charge a customer.

## 2. Database Schema (PostgreSQL 16+)

```sql
CREATE TABLE accounts (
    account_id     BIGINT PRIMARY KEY,
    owner_id       BIGINT NOT NULL,
    currency       CHAR(3) NOT NULL,
    balance_cents  BIGINT NOT NULL CHECK (balance_cents >= 0),
    status         VARCHAR(16) NOT NULL CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED')),
    version        BIGINT NOT NULL DEFAULT 0,
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Append-only immutable transaction header with client idempotency key
CREATE TABLE ledger_transactions (
    tx_id            UUID PRIMARY KEY,
    idempotency_key  VARCHAR(128) NOT NULL UNIQUE,
    reference        VARCHAR(255) NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Double-entry immutable ledger lines
CREATE TABLE ledger_entries (
    entry_id    BIGSERIAL,
    tx_id       UUID NOT NULL REFERENCES ledger_transactions(tx_id),
    account_id  BIGINT NOT NULL REFERENCES accounts(account_id),
    amount_cents BIGINT NOT NULL CHECK (amount_cents <> 0), -- negative=debit, positive=credit
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (entry_id, created_at)
) PARTITION BY RANGE (created_at);

CREATE INDEX idx_ledger_account_time ON ledger_entries (account_id, created_at DESC);
```

## 3. Deadlock-Free Account Transfer (Deterministic Lock Ordering)
When Account A transfers to Account B simultaneously as B transfers to A, locking `(A then B)` vs `(B then A)` causes deadlocks. **Fix:** Always sort account IDs ascending before issuing `SELECT ... FOR UPDATE`!

```java
package com.example.banking;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
public class LedgerTransferService {

    private final AccountRepository accountRepo;
    private final LedgerRepository ledgerRepo;

    public LedgerTransferService(AccountRepository accountRepo, LedgerRepository ledgerRepo) {
        this.accountRepo = accountRepo;
        this.ledgerRepo = ledgerRepo;
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public UUID transfer(Long fromId, Long toId, long amountCents, String idempotencyKey) {
        if (amountCents <= 0 || fromId.equals(toId)) {
            throw new IllegalArgumentException("Invalid transfer parameters");
        }

        // 1. Idempotency check (UNIQUE constraint guards against concurrent duplicate requests)
        UUID txId = UUID.randomUUID();
        if (!ledgerRepo.tryInsertTransaction(txId, idempotencyKey, "P2P_TRANSFER")) {
            return ledgerRepo.findTxIdByIdempotencyKey(idempotencyKey);
        }

        // 2. Deterministic ascending lock order prevents AB-BA deadlocks
        Long firstLockId  = Math.min(fromId, toId);
        Long secondLockId = Math.max(fromId, toId);
        List<Account> locked = accountRepo.findAllByIdInOrderForUpdate(List.of(firstLockId, secondLockId));

        Account from = locked.stream().filter(a -> a.getId().equals(fromId)).findFirst().orElseThrow();
        Account to   = locked.stream().filter(a -> a.getId().equals(toId)).findFirst().orElseThrow();

        if (!from.getCurrency().equals(to.getCurrency())) {
            throw new IllegalStateException("Currency mismatch");
        }
        if (from.getBalanceCents() < amountCents) {
            throw new IllegalStateException("Insufficient funds");
        }

        // 3. Mutate balances + append balanced double-entry rows
        accountRepo.adjustBalance(fromId, -amountCents);
        accountRepo.adjustBalance(toId, +amountCents);
        ledgerRepo.insertEntry(txId, fromId, -amountCents);
        ledgerRepo.insertEntry(txId, toId, +amountCents);

        return txId;
    }
}
```

## 4. Failure Scenarios & High Availability
- **Zero RPO Requirement:** Configure **Synchronous Streaming Replication** (`synchronous_commit = remote_apply` or `on` with `synchronous_standby_names = 'FIRST 1 (standby1, standby2)'`) so committed transfers survive primary hardware failure without losing a single rupee/dollar.
- **Hot System Account (e.g., Merchant Settlement / Fee Account):** If millions of transfers credit one central platform fee account, lock contention stalls all transfers. **Solution:** Shard the fee account into 32 sub-accounts or defer platform fee aggregation via batch settlement from `ledger_entries`.
