-- Useful indexes for common account, customer and transaction lookups.
CREATE INDEX idx_accounts_customer_id ON accounts(customer_id);
CREATE INDEX idx_accounts_branch_status ON accounts(branch_id, account_status);
CREATE INDEX idx_transactions_from_created ON banking_transactions(from_account_id, created_at DESC);
CREATE INDEX idx_transactions_to_created ON banking_transactions(to_account_id, created_at DESC);
CREATE INDEX idx_transactions_created_at ON banking_transactions(created_at DESC);
CREATE INDEX idx_ledger_account_created ON account_ledger(account_id, created_at DESC);
CREATE INDEX idx_audit_table_changed ON audit_logs(table_name, changed_at DESC);

-- UNIQUE constraints already create indexes for email, phone, account_number,
-- branch_code, idempotency_key and the ledger/transaction unique key.
