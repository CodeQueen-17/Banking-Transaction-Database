-- Compare plans before and after indexes if you want to demonstrate the effect.
EXPLAIN ANALYZE
SELECT * FROM banking_transactions
WHERE from_account_id = 10
ORDER BY created_at DESC
LIMIT 20;

EXPLAIN ANALYZE
SELECT * FROM accounts
WHERE customer_id = 100;

EXPLAIN (ANALYZE, BUFFERS)
SELECT a.account_id, a.account_number, sum(l.amount) AS total_movement
FROM accounts a
JOIN account_ledger l ON l.account_id = a.account_id
GROUP BY a.account_id, a.account_number
ORDER BY total_movement DESC
LIMIT 20;

-- Refresh planner statistics after bulk data generation.
ANALYZE customers;
ANALYZE accounts;
ANALYZE banking_transactions;
ANALYZE account_ledger;
