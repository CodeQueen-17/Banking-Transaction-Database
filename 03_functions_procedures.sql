-- Main transaction function.
-- It locks affected accounts, checks funds/status, updates balances, writes
-- the transaction + ledger, and makes repeated requests idempotent.
CREATE OR REPLACE FUNCTION process_bank_transaction(
    p_transaction_type VARCHAR,
    p_from_account_id BIGINT,
    p_to_account_id BIGINT,
    p_amount NUMERIC,
    p_idempotency_key VARCHAR,
    p_description TEXT DEFAULT NULL
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_transaction_id BIGINT;
    v_inserted_key   INTEGER;
    v_from_balance   NUMERIC(15,2);
    v_to_balance     NUMERIC(15,2);
    v_from_status    VARCHAR(12);
    v_to_status      VARCHAR(12);
BEGIN
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be greater than zero';
    END IF;
    IF p_idempotency_key IS NULL OR length(trim(p_idempotency_key)) = 0 THEN
        RAISE EXCEPTION 'Idempotency key is required';
    END IF;
    IF p_transaction_type NOT IN ('DEPOSIT', 'WITHDRAWAL', 'TRANSFER') THEN
        RAISE EXCEPTION 'Unsupported transaction type: %', p_transaction_type;
    END IF;

    -- Reserve the request key. A concurrent duplicate waits for the first
    -- transaction to finish; only one caller can reserve this key.
    INSERT INTO idempotency_keys(idempotency_key)
    VALUES (p_idempotency_key)
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS v_inserted_key = ROW_COUNT;

    IF v_inserted_key = 0 THEN
        SELECT transaction_id INTO v_transaction_id
        FROM idempotency_keys
        WHERE idempotency_key = p_idempotency_key;
        IF v_transaction_id IS NULL THEN
            RAISE EXCEPTION 'This idempotency key is currently being processed; retry shortly';
        END IF;
        RETURN v_transaction_id;
    END IF;

    IF p_transaction_type = 'DEPOSIT' THEN
        IF p_from_account_id IS NOT NULL OR p_to_account_id IS NULL THEN
            RAISE EXCEPTION 'Deposit requires only a destination account';
        END IF;
        SELECT balance, account_status INTO v_to_balance, v_to_status
        FROM accounts WHERE account_id = p_to_account_id FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Destination account not found'; END IF;
        IF v_to_status <> 'ACTIVE' THEN RAISE EXCEPTION 'Destination account is not active'; END IF;

        UPDATE accounts SET balance = balance + p_amount
        WHERE account_id = p_to_account_id
        RETURNING balance INTO v_to_balance;

    ELSIF p_transaction_type = 'WITHDRAWAL' THEN
        IF p_from_account_id IS NULL OR p_to_account_id IS NOT NULL THEN
            RAISE EXCEPTION 'Withdrawal requires only a source account';
        END IF;
        SELECT balance, account_status INTO v_from_balance, v_from_status
        FROM accounts WHERE account_id = p_from_account_id FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Source account not found'; END IF;
        IF v_from_status <> 'ACTIVE' THEN RAISE EXCEPTION 'Source account is not active'; END IF;
        IF v_from_balance < p_amount THEN RAISE EXCEPTION 'Insufficient funds'; END IF;

        UPDATE accounts SET balance = balance - p_amount
        WHERE account_id = p_from_account_id
        RETURNING balance INTO v_from_balance;

    ELSE
        IF p_from_account_id IS NULL OR p_to_account_id IS NULL
           OR p_from_account_id = p_to_account_id THEN
            RAISE EXCEPTION 'Transfer requires two different accounts';
        END IF;

        -- Lock both rows in ascending order to reduce deadlock risk.
        PERFORM 1 FROM accounts
        WHERE account_id IN (p_from_account_id, p_to_account_id)
        ORDER BY account_id
        FOR UPDATE;
        IF (SELECT count(*) FROM accounts
            WHERE account_id IN (p_from_account_id, p_to_account_id)) <> 2 THEN
            RAISE EXCEPTION 'Source or destination account not found';
        END IF;

        SELECT balance, account_status INTO v_from_balance, v_from_status
        FROM accounts WHERE account_id = p_from_account_id;
        SELECT balance, account_status INTO v_to_balance, v_to_status
        FROM accounts WHERE account_id = p_to_account_id;

        IF v_from_status <> 'ACTIVE' OR v_to_status <> 'ACTIVE' THEN
            RAISE EXCEPTION 'Both accounts must be active';
        END IF;
        IF v_from_balance < p_amount THEN RAISE EXCEPTION 'Insufficient funds'; END IF;

        UPDATE accounts SET balance = balance - p_amount
        WHERE account_id = p_from_account_id
        RETURNING balance INTO v_from_balance;
        UPDATE accounts SET balance = balance + p_amount
        WHERE account_id = p_to_account_id
        RETURNING balance INTO v_to_balance;
    END IF;

    INSERT INTO banking_transactions(
        transaction_type, from_account_id, to_account_id, amount,
        transaction_status, idempotency_key, description
    ) VALUES (
        p_transaction_type, p_from_account_id, p_to_account_id, p_amount,
        'POSTED', p_idempotency_key, p_description
    ) RETURNING transaction_id INTO v_transaction_id;

    IF p_transaction_type IN ('WITHDRAWAL', 'TRANSFER') THEN
        INSERT INTO account_ledger(transaction_id, account_id, entry_type, amount, balance_after)
        VALUES (v_transaction_id, p_from_account_id, 'DEBIT', p_amount, v_from_balance);
    END IF;

    IF p_transaction_type IN ('DEPOSIT', 'TRANSFER') THEN
        INSERT INTO account_ledger(transaction_id, account_id, entry_type, amount, balance_after)
        VALUES (v_transaction_id, p_to_account_id, 'CREDIT', p_amount, v_to_balance);
    END IF;

    UPDATE idempotency_keys
    SET transaction_id = v_transaction_id
    WHERE idempotency_key = p_idempotency_key;

    RETURN v_transaction_id;
END;
$$;

-- Example stored procedure: apply interest to all active savings accounts.
-- The caller supplies a monthly idempotency prefix, e.g. 'INTEREST-2026-12'.
CREATE OR REPLACE PROCEDURE apply_savings_interest(
    p_annual_rate NUMERIC,
    p_period_key VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_interest NUMERIC(15,2);
BEGIN
    IF p_annual_rate < 0 OR p_annual_rate > 1 THEN
        RAISE EXCEPTION 'Annual rate must be between 0 and 1 (e.g. 0.05 for 5%%)';
    END IF;

    FOR r IN
        SELECT account_id, balance
        FROM accounts
        WHERE account_type = 'SAVINGS' AND account_status = 'ACTIVE'
        ORDER BY account_id
    LOOP
        v_interest := round(r.balance * p_annual_rate / 12, 2);
        IF v_interest > 0 THEN
            PERFORM process_bank_transaction(
                'DEPOSIT', NULL, r.account_id, v_interest,
                p_period_key || '-ACCOUNT-' || r.account_id,
                'Monthly savings interest'
            );
        END IF;
    END LOOP;
END;
$$;
