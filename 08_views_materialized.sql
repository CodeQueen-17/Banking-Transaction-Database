CREATE OR REPLACE VIEW v_account_summary AS
SELECT a.account_id, a.account_number, a.account_type, a.balance, a.account_status,
       c.customer_id, c.first_name, c.last_name, c.email, b.branch_name, b.city AS branch_city
FROM accounts a
JOIN customers c ON c.customer_id = a.customer_id
JOIN branches b ON b.branch_id = a.branch_id;

CREATE OR REPLACE VIEW v_transaction_details AS
SELECT t.transaction_id, t.transaction_type, t.amount, t.transaction_status,
       t.created_at, t.description,
       fa.account_number AS from_account_number,
       ta.account_number AS to_account_number
FROM banking_transactions t
LEFT JOIN accounts fa ON fa.account_id = t.from_account_id
LEFT JOIN accounts ta ON ta.account_id = t.to_account_id;

CREATE MATERIALIZED VIEW mv_monthly_transaction_summary AS
SELECT date_trunc('month', created_at)::date AS transaction_month,
       transaction_type,
       count(*) AS transaction_count,
       sum(amount) AS total_amount
FROM banking_transactions
WHERE transaction_status = 'POSTED'
GROUP BY date_trunc('month', created_at)::date, transaction_type;

-- Refresh after new transactions:
-- REFRESH MATERIALIZED VIEW mv_monthly_transaction_summary;
