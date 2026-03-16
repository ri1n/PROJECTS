-- IM.sql - cleanup script

-- clear all data (reverse order)
TRUNCATE TABLE wishlist_items CASCADE;
TRUNCATE TABLE wishlist CASCADE;
TRUNCATE TABLE user_sessions CASCADE;
TRUNCATE TABLE shipping CASCADE;
TRUNCATE TABLE reviews CASCADE;
TRUNCATE TABLE payments CASCADE;
TRUNCATE TABLE order_items CASCADE;
TRUNCATE TABLE orders CASCADE;
TRUNCATE TABLE cart_items CASCADE;
TRUNCATE TABLE shopping_carts CASCADE;
TRUNCATE TABLE addresses CASCADE;
TRUNCATE TABLE customers CASCADE;
TRUNCATE TABLE products CASCADE;
TRUNCATE TABLE categories CASCADE;
TRUNCATE TABLE discounts CASCADE;
TRUNCATE TABLE employees CASCADE;
TRUNCATE TABLE login_attempts CASCADE;
TRUNCATE TABLE audit_log CASCADE;

-- reset sequences to start at 1
ALTER SEQUENCE addresses_address_id_seq RESTART WITH 1;
ALTER SEQUENCE audit_log_audit_id_seq RESTART WITH 1;
ALTER SEQUENCE cart_items_cart_item_id_seq RESTART WITH 1;
ALTER SEQUENCE categories_category_id_seq RESTART WITH 1;
ALTER SEQUENCE customers_customer_id_seq RESTART WITH 1;
ALTER SEQUENCE discounts_discount_id_seq RESTART WITH 1;
ALTER SEQUENCE employees_employee_id_seq RESTART WITH 1;
ALTER SEQUENCE login_attempts_attempt_id_seq RESTART WITH 1;
ALTER SEQUENCE order_items_order_item_id_seq RESTART WITH 1;
ALTER SEQUENCE orders_order_id_seq RESTART WITH 1;
ALTER SEQUENCE payments_payment_id_seq RESTART WITH 1;
ALTER SEQUENCE products_product_id_seq RESTART WITH 1;
ALTER SEQUENCE reviews_review_id_seq RESTART WITH 1;
ALTER SEQUENCE shipping_shipping_id_seq RESTART WITH 1;
ALTER SEQUENCE shopping_carts_cart_id_seq RESTART WITH 1;
ALTER SEQUENCE wishlist_items_wishlist_item_id_seq RESTART WITH 1;
ALTER SEQUENCE wishlist_wishlist_id_seq RESTART WITH 1;


-- Starts at 1000

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_sequences WHERE schemaname = 'public' AND sequencename = 'order_id_seq') THEN
        ALTER SEQUENCE order_id_seq RESTART WITH 1000;
    END IF;
END $$;

SELECT 'Database cleaned and ready for testing' as status;