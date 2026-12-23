-- Demonstration 1: COMMIT.
BEGIN;
UPDATE accounts SET balance = balance + 10
WHERE account_id = (SELECT min(account_id) FROM accounts);
COMMIT;

-- Demonstration 2: ROLLBACK (the balance change is discarded).
BEGIN;
UPDATE accounts SET balance = balance + 999999
WHERE account_id = (SELECT min(account_id) FROM accounts);
ROLLBACK;

-- Demonstration 3: SAVEPOINT.
BEGIN;
UPDATE accounts SET balance = balance + 25
WHERE account_id = (SELECT min(account_id) FROM accounts);
SAVEPOINT before_second_change;
UPDATE accounts SET balance = balance + 500
WHERE account_id = (SELECT max(account_id) FROM accounts);
ROLLBACK TO SAVEPOINT before_second_change;
COMMIT;

-- These examples are intentionally small test changes. For actual money
-- movements, call process_bank_transaction() instead of editing balances directly.
