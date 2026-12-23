# Banking Transaction & Account Management Database

A PostgreSQL-only banking database assignment. It contains relational schema design,
sample data generation, SQL query examples, PL/pgSQL functions and procedures,
triggers, audit logging, views, materialized views, transaction examples,
indexes, query-plan analysis, validation tests, and concurrency/idempotency tests.

## Technology

- PostgreSQL 14+ recommended
- pgAdmin 4
- SQL / PL/pgSQL

No frontend or backend application is required.

## Project files and execution order

Run the scripts in this order. Use pgAdmin 4 Query Tool connected to the
`banking_management_db` database unless noted otherwise.

1. `00_create_database.sql` — run while connected to the default `postgres` database.
2. `01_tables.sql` — create tables, constraints and relationships.
3. `02_indexes.sql` — create indexes.
4. `03_functions_procedures.sql` — create transaction function and interest procedure.
5. `04_triggers_audit.sql` — create audit trigger function and triggers.
6. `05_seed_data.sql` — insert branches, 1,000 customers and 1,000 accounts.
7. `06_bulk_transactions.sql` — generate 10,000 posted transactions through the transaction function.
8. `07_joins_subqueries_cte_window.sql` — run advanced SQL examples.
9. `08_views_materialized.sql` — create views and materialized view.
10. `09_transaction_management.sql` — demonstrate COMMIT, ROLLBACK and SAVEPOINT.
11. `10_performance_analysis.sql` — run EXPLAIN ANALYZE and ANALYZE.
12. `11_validation_testing.sql` — run valid and invalid transaction tests.
13. `12_concurrency_testing.sql` — follow the two-session concurrency test comments.

Run each file once, in order. If you need a clean rerun, drop and recreate the
database first; do not rerun table-creation scripts on top of existing tables.

## Create and connect to the database

1. Open pgAdmin 4 and connect to your PostgreSQL server.
2. Open Query Tool while connected to the default `postgres` database.
3. Execute `00_create_database.sql`.
4. In Object Explorer, right-click Databases and choose Refresh.
5. Select `banking_management_db`, then open Query Tool.
6. Execute scripts 01 through 12 in order.

If the database already exists, skip script 00 and connect to the existing database.

## Main database objects

### Tables
- `branches`
- `customers`
- `accounts`
- `banking_transactions`
- `account_ledger`
- `idempotency_keys`
- `audit_logs`

### Relationships
- One customer can own multiple accounts.
- Each account belongs to one branch.
- A transaction can debit one account, credit one account, or both for a transfer.
- Each ledger entry belongs to one transaction and one account.
- Audit rows record changes to customers, accounts and banking transactions.

### Transaction processing
Use `process_bank_transaction()` for deposits, withdrawals and transfers.
It validates input, locks affected accounts, checks available funds, updates
balances, creates a transaction record and ledger entries, and uses an
idempotency key to prevent the same request from being posted twice.

Example:
```sql
SELECT process_bank_transaction(
  'DEPOSIT', NULL, 1, 500.00, 'MY-UNIQUE-REQUEST-001', 'Cash deposit'
);
```

For a transfer:
```sql
SELECT process_bank_transaction(
  'TRANSFER', 1, 2, 250.00, 'MY-UNIQUE-REQUEST-002', 'Transfer to account 2'
);
```

The idempotency key must be unique per logical request. Reusing the same key
returns the original transaction ID and does not apply the movement again.

### Stored procedure
`apply_savings_interest(p_annual_rate, p_period_key)` calculates monthly
interest for active savings accounts. Example:
```sql
CALL apply_savings_interest(0.05, 'INTEREST-2026-12');
```
The period key should be unique for each interest run.

## Normalization

- **1NF:** Each column stores a single atomic value; there are no repeating groups.
- **2NF:** Tables use single-column primary keys, and non-key attributes depend on the whole key.
- **3NF:** Customer, branch, account, transaction and ledger facts are separated;
  non-key attributes are not stored as transitive dependencies in unrelated tables.

## Performance analysis

`10_performance_analysis.sql` runs `EXPLAIN ANALYZE` and `EXPLAIN (ANALYZE, BUFFERS)`.
Review the execution time, scan type, actual rows and buffer statistics in pgAdmin.
Planner results depend on PostgreSQL version, hardware, cache state and data volume;
do not claim a specific speed improvement without recording your own results.

## Testing and expected counts

After the seed and bulk scripts complete:
```sql
SELECT count(*) FROM customers;              -- 1000
SELECT count(*) FROM accounts;               -- 1000
SELECT count(*) FROM banking_transactions;   -- 10000
```
`account_ledger` should contain 10,000 rows because the generated bulk records
are deposits or withdrawals (one ledger entry each).

The validation script includes valid deposits, withdrawals and transfers,
negative amount rejection, insufficient-funds rejection, same-account transfer
rejection and duplicate-key testing.

## Concurrency test

Open two Query Tool windows connected to the same database. Follow the comments
in `12_concurrency_testing.sql`. Run the same idempotency-key request in both
sessions. The unique key reservation ensures that only one logical transaction
is posted. Row-level locks protect balances from concurrent updates.

## Important notes

- This is an educational assignment, not a production banking platform.
- Do not use real customer information or real banking credentials.
- Use a fresh database for a clean execution.
- Run scripts in the listed order.
- Keep the `EXPLAIN ANALYZE` output from your own pgAdmin run for the final report.
- For production systems, additional controls such as role-based permissions,
  stronger operational monitoring, reconciliation, backup/restore procedures,
  regulatory controls and independent security review are required.
