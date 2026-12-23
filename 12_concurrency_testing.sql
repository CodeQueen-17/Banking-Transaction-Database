-- Duplicate request protection:
-- Execute the exact same SELECT in two pgAdmin Query Tool sessions at nearly
-- the same time, using the same idempotency key. Only one transaction should
-- be posted; both callers should receive the same transaction_id.
SELECT process_bank_transaction(
    'DEPOSIT', NULL, 1, 75.00, 'CONCURRENT-SAME-KEY-001',
    'Concurrent idempotency test'
);

-- Row-locking demonstration:
-- Session A:
-- BEGIN;
-- SELECT account_id, balance FROM accounts WHERE account_id = 1 FOR UPDATE;
-- (wait; keep this transaction open)
--
-- Session B:
-- UPDATE accounts SET balance = balance + 1 WHERE account_id = 1;
-- (this statement waits until Session A commits or rolls back)
--
-- Session A:
-- COMMIT;
--
-- The processing function itself uses SELECT ... FOR UPDATE and locks both
-- transfer accounts in ascending account_id order to reduce lost updates and
-- deadlock risk. PostgreSQL still reports a deadlock if other custom SQL
-- locks rows in conflicting orders; retry the whole transaction in that case.
