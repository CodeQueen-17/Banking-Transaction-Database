-- Valid deposit. Re-running with the same key returns the original transaction ID
-- and does not credit the account a second time.
SELECT process_bank_transaction(
    'DEPOSIT', NULL, 1, 500.00, 'TEST-DEPOSIT-001', 'Valid deposit test'
);

-- Valid withdrawal (only run if account 1 has at least 100).
SELECT process_bank_transaction(
    'WITHDRAWAL', 1, NULL, 100.00, 'TEST-WITHDRAWAL-001', 'Valid withdrawal test'
);

-- Valid transfer: account 1 to account 2.
SELECT process_bank_transaction(
    'TRANSFER', 1, 2, 50.00, 'TEST-TRANSFER-001', 'Valid transfer test'
);

-- Invalid cases are caught so the script can continue.
DO $$
BEGIN
    BEGIN
        PERFORM process_bank_transaction('DEPOSIT', NULL, 1, -5, 'BAD-NEGATIVE', 'Invalid amount');
        RAISE NOTICE 'ERROR: negative amount was unexpectedly accepted';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Expected invalid amount rejected: %', SQLERRM;
    END;

    BEGIN
        PERFORM process_bank_transaction('WITHDRAWAL', 1, NULL, 999999999, 'BAD-INSUFFICIENT', 'Insufficient funds');
        RAISE NOTICE 'ERROR: insufficient funds were unexpectedly accepted';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Expected insufficient funds rejected: %', SQLERRM;
    END;

    BEGIN
        PERFORM process_bank_transaction('TRANSFER', 1, 1, 10, 'BAD-SAME-ACCOUNT', 'Same account');
        RAISE NOTICE 'ERROR: same-account transfer was unexpectedly accepted';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Expected same-account transfer rejected: %', SQLERRM;
    END;
END;
$$;

-- Duplicate idempotency test: both calls should return the same transaction ID.
SELECT process_bank_transaction('DEPOSIT', NULL, 1, 25, 'TEST-DUPLICATE-001', 'Duplicate test');
SELECT process_bank_transaction('DEPOSIT', NULL, 1, 25, 'TEST-DUPLICATE-001', 'Duplicate test');

-- Audit and count checks.
SELECT count(*) AS customer_count FROM customers;
SELECT count(*) AS account_count FROM accounts;
SELECT count(*) AS transaction_count FROM banking_transactions;
SELECT count(*) AS ledger_entry_count FROM account_ledger;
SELECT count(*) AS audit_record_count FROM audit_logs;
