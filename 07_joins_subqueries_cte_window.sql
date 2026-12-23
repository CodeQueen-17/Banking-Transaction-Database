-- 1. JOIN: customer, account and branch details.
SELECT c.customer_id, c.first_name, c.last_name, a.account_number,
       a.account_type, a.balance, b.branch_name
FROM customers c
JOIN accounts a ON a.customer_id = c.customer_id
JOIN branches b ON b.branch_id = a.branch_id
ORDER BY c.customer_id
LIMIT 25;

-- 2. Subquery: accounts whose balance is above the overall average.
SELECT account_id, account_number, balance
FROM accounts
WHERE balance > (SELECT avg(balance) FROM accounts)
ORDER BY balance DESC;

-- 3. CTE: total posted transaction amount per account.
WITH account_activity AS (
    SELECT account_id, sum(amount) AS total_movement, count(*) AS transaction_count
    FROM account_ledger
    GROUP BY account_id
)
SELECT a.account_number, c.first_name, aa.total_movement, aa.transaction_count
FROM account_activity aa
JOIN accounts a ON a.account_id = aa.account_id
JOIN customers c ON c.customer_id = a.customer_id
ORDER BY aa.total_movement DESC
LIMIT 20;

-- 4. Window function: rank accounts by balance.
SELECT account_id, account_number, balance,
       RANK() OVER (ORDER BY balance DESC) AS balance_rank,
       DENSE_RANK() OVER (PARTITION BY account_type ORDER BY balance DESC) AS type_rank
FROM accounts;

-- 5. Window function: running credit/debit total per account.
SELECT account_id, ledger_id, entry_type, amount, created_at,
       SUM(CASE WHEN entry_type = 'CREDIT' THEN amount ELSE -amount END)
       OVER (PARTITION BY account_id ORDER BY ledger_id) AS running_net_movement
FROM account_ledger
ORDER BY account_id, ledger_id
LIMIT 100;
