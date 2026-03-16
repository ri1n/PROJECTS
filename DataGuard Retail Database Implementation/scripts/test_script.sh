#!/bin/bash
# DataGuard Retail - Database Test Script
# Testss: signups, stock, admin tasks, audit logs

DB_NAME="dataguard_test_db"

# (change to actual psql path)
PSQL_PATH="C:\Program Files\PostgreSQL\18\bin\psql.exe"

echo "=========================================="
echo "Testing My DataGuard Retail Database"
echo "=========================================="
echo ""

# checks psql exists
if [ ! -f "$PSQL_PATH" ]; then
    echo "ERROR: Cannot find PostgreSQL!"
    echo "Please check the path in this script."
    exit 1
fi

# drop old test database
echo "1. Cleaning up old test database..."
"$PSQL_PATH" -U postgres -c "DROP DATABASE IF EXISTS $DB_NAME;" 2>/dev/null


# new test database
echo "2. Creating fresh test database..."
"$PSQL_PATH" -U postgres -c "CREATE DATABASE $DB_NAME;"

# load database design
echo "3. Loading my database design..."
"$PSQL_PATH" -U postgres -d "$DB_NAME" -f "database_schema_final.sql"

echo ""
echo "--- Starting Actual Tests ---"
echo ""

# TEST 1: customer registration
echo "TEST 1: Customer Registration"
echo "Testing new customer can register with address"
"$PSQL_PATH" -U postgres -d "$DB_NAME" <<'SQL'
-- make fake customer
INSERT INTO customers (email,password_hash,first_name,last_name,gdpr_consent)

VALUES ('testacc@test.com','secret123','test','account',true);

-- give address
INSERT INTO addresses (customer_id, street_address, city, postal_code, is_default)
VALUES (currval('customers_customer_id_seq'), '67 ABC ROAD', 'Coventry', 'CV4 6BD', true);

SELECT 'SUCCESS - Customer created:' as message, customer_id, email FROM customers WHERE email = 'testacc@test.com';
SQL

echo ""
# TEST 2: stock management
echo "TEST 2: Stock Management"
echo "What we're testing: Add product and update stock levels"
"$PSQL_PATH" -U postgres -d "$DB_NAME" <<'SQL'
-- add sample product
INSERT INTO products (name, price, cost_price, sku, stock_quantity)
VALUES ('Cat Hat', 10.67, 7.25, 'CATHAT', 10);

-- sell 3 (reduce stock)
SELECT update_product_stock(1, -3);

-- check new stock level
SELECT 'SUCCESS - Stock updated:' as message, name, stock_quantity FROM products WHERE product_id = 1;
SQL

echo ""
# TEST 3: admin tasks
echo "TEST 3: Admin Tasks"
echo "What we're testing: GDPR compliance and audit logging"
"$PSQL_PATH" -U postgres -d "$DB_NAME" <<'SQL'
-- Test GDPR: Remove customer's personal data
SELECT gdpr_anonymise_customer(1);

-- Check data was hidden
SELECT 'SUCCESS - Customer anonymised:' as message, email, first_name FROM customers WHERE customer_id = 1;



-- Count how many actions were logged
SELECT 'SUCCESS - Actions logged:' as message, COUNT(*) as total_actions FROM audit_log;
SQL

echo ""
# Show what got logged
echo "checking audit log"
"$PSQL_PATH" -U postgres -d "$DB_NAME" <<'SQL'
SELECT 'Recent activity log:' as note;
SELECT 
    'Table: ' || table_name as what_changed,
    'Action: ' || action as what_happened,
    'By: ' || changed_by as who_did_it,
    'At: ' || TO_CHAR(changed_at, 'HH24:MI:SS') as when_it_happened
FROM audit_log 
ORDER BY audit_id 
LIMIT 5;
SQL

echo ""
echo "=========================================="
echo "All tests finished!"
echo "If you see 'SUCCESS' messages above, everything works."
echo "=========================================="