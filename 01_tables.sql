-- Run this file in banking_management_db.
CREATE TABLE branches (
    branch_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    branch_code     VARCHAR(12) NOT NULL UNIQUE,
    branch_name     VARCHAR(100) NOT NULL,
    city            VARCHAR(80) NOT NULL,
    address         TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE customers (
    customer_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name      VARCHAR(60) NOT NULL,
    last_name       VARCHAR(60) NOT NULL,
    email           VARCHAR(255) NOT NULL UNIQUE,
    phone           VARCHAR(20) NOT NULL UNIQUE,
    date_of_birth   DATE NOT NULL CHECK (date_of_birth < CURRENT_DATE),
    address         TEXT,
    city            VARCHAR(80),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    customer_status VARCHAR(12) NOT NULL DEFAULT 'ACTIVE'
                    CHECK (customer_status IN ('ACTIVE', 'INACTIVE', 'BLOCKED'))
);

CREATE TABLE accounts (
    account_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id     BIGINT NOT NULL REFERENCES customers(customer_id),
    branch_id       BIGINT NOT NULL REFERENCES branches(branch_id),
    account_number  VARCHAR(20) NOT NULL UNIQUE,
    account_type    VARCHAR(15) NOT NULL
                    CHECK (account_type IN ('SAVINGS', 'CURRENT', 'SALARY')),
    balance         NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (balance >= 0),
    account_status  VARCHAR(12) NOT NULL DEFAULT 'ACTIVE'
                    CHECK (account_status IN ('ACTIVE', 'FROZEN', 'CLOSED')),
    opened_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_customer_account_type UNIQUE (customer_id, account_number)
);

-- One row represents one business transaction. Transfers have both account IDs.
CREATE TABLE banking_transactions (
    transaction_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    transaction_type    VARCHAR(12) NOT NULL
                        CHECK (transaction_type IN ('DEPOSIT', 'WITHDRAWAL', 'TRANSFER')),
    from_account_id     BIGINT REFERENCES accounts(account_id),
    to_account_id       BIGINT REFERENCES accounts(account_id),
    amount              NUMERIC(15,2) NOT NULL CHECK (amount > 0),
    transaction_status  VARCHAR(12) NOT NULL DEFAULT 'POSTED'
                        CHECK (transaction_status IN ('POSTED', 'FAILED', 'PENDING')),
    idempotency_key     VARCHAR(100) UNIQUE,
    description         TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_transaction_accounts CHECK (
        (transaction_type = 'DEPOSIT' AND from_account_id IS NULL AND to_account_id IS NOT NULL)
        OR
        (transaction_type = 'WITHDRAWAL' AND from_account_id IS NOT NULL AND to_account_id IS NULL)
        OR
        (transaction_type = 'TRANSFER' AND from_account_id IS NOT NULL AND to_account_id IS NOT NULL
         AND from_account_id <> to_account_id)
    )
);

-- Ledger is the immutable account-level movement history.
CREATE TABLE account_ledger (
    ledger_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    transaction_id  BIGINT NOT NULL REFERENCES banking_transactions(transaction_id),
    account_id      BIGINT NOT NULL REFERENCES accounts(account_id),
    entry_type      VARCHAR(10) NOT NULL CHECK (entry_type IN ('CREDIT', 'DEBIT')),
    amount          NUMERIC(15,2) NOT NULL CHECK (amount > 0),
    balance_after   NUMERIC(15,2) NOT NULL CHECK (balance_after >= 0),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- A separate key table serializes requests that reuse the same idempotency key.
CREATE TABLE idempotency_keys (
    idempotency_key VARCHAR(100) PRIMARY KEY,
    transaction_id  BIGINT UNIQUE REFERENCES banking_transactions(transaction_id),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE audit_logs (
    audit_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name      TEXT NOT NULL,
    operation       VARCHAR(10) NOT NULL,
    record_id       TEXT,
    old_data        JSONB,
    new_data        JSONB,
    changed_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    changed_by      TEXT NOT NULL DEFAULT current_user
);

COMMENT ON TABLE banking_transactions IS
'Business-level deposit, withdrawal and transfer records; use process_bank_transaction() to post transactions.';
COMMENT ON TABLE account_ledger IS
'Account-level debit and credit entries created by the transaction processing function.';
