-- Small reference data and 1,000 customers with 1,000 accounts.
INSERT INTO branches(branch_code, branch_name, city, address) VALUES
('CHN001', 'Chennai Main Branch', 'Chennai', 'Anna Salai, Chennai'),
('BLR001', 'Bengaluru Central Branch', 'Bengaluru', 'MG Road, Bengaluru'),
('HYD001', 'Hyderabad Branch', 'Hyderabad', 'Abids, Hyderabad'),
('MUM001', 'Mumbai Branch', 'Mumbai', 'Fort, Mumbai')
ON CONFLICT (branch_code) DO NOTHING;

INSERT INTO customers(first_name, last_name, email, phone, date_of_birth, address, city)
SELECT
    'Customer' || g,
    'Test',
    'customer' || g || '@example.com',
    '9' || lpad(g::text, 9, '0'),
    DATE '1980-01-01' + ((g % 9000)::int),
    'Address ' || g,
    CASE WHEN g % 4 = 0 THEN 'Chennai'
         WHEN g % 4 = 1 THEN 'Bengaluru'
         WHEN g % 4 = 2 THEN 'Hyderabad' ELSE 'Mumbai' END
FROM generate_series(1, 1000) AS g
ON CONFLICT (email) DO NOTHING;

INSERT INTO accounts(customer_id, branch_id, account_number, account_type, balance)
SELECT c.customer_id,
       ((c.customer_id - 1) % 4) + 1,
       '1000' || lpad(c.customer_id::text, 10, '0'),
       CASE WHEN c.customer_id % 5 = 0 THEN 'CURRENT'
            WHEN c.customer_id % 3 = 0 THEN 'SALARY' ELSE 'SAVINGS' END,
       100000.00
FROM customers c
WHERE c.email LIKE 'customer%@example.com'
ON CONFLICT (account_number) DO NOTHING;

-- Verify counts after running this file:
-- SELECT count(*) FROM customers;
-- SELECT count(*) FROM accounts;
