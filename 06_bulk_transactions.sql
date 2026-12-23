-- Generate 10,000 posted test transactions through the real processing function.
-- This updates balances and creates ledger + audit records consistently.
DO $$
DECLARE
    i BIGINT;
    v_account_id BIGINT;
    v_type VARCHAR(12);
    v_amount NUMERIC(10,2);
BEGIN
    FOR i IN 1..10000 LOOP
        SELECT account_id INTO v_account_id
        FROM accounts
        ORDER BY random()
        LIMIT 1;

        v_type := CASE WHEN random() < 0.5 THEN 'DEPOSIT' ELSE 'WITHDRAWAL' END;
        v_amount := round((100 + random() * 900)::numeric, 2);

        -- Initial balances are 100,000, so these test withdrawals are safe.
        PERFORM process_bank_transaction(
            v_type,
            CASE WHEN v_type = 'WITHDRAWAL' THEN v_account_id ELSE NULL END,
            CASE WHEN v_type = 'DEPOSIT' THEN v_account_id ELSE NULL END,
            v_amount,
            'SEED-TXN-' || i,
            'Generated sample transaction ' || i
        );
    END LOOP;
END;
$$;

-- Expected after successful execution:
-- SELECT count(*) FROM banking_transactions; -- 10000
-- SELECT count(*) FROM account_ledger;        -- 10000 (one entry per deposit/withdrawal)
