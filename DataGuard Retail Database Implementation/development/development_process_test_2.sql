--
-- PostgreSQL database dump
--

\restrict fc80MbcakH9VS1rOcWVL2OgVshecqaIeeA4UJvQmCeNNTewBmdW6Lb5gvgenYxA

-- Dumped from database version 18.1
-- Dumped by pg_dump version 18.1

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: apply_discount_to_order(integer, character varying); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.apply_discount_to_order(IN p_order_id integer, IN p_discount_code character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
v_discount_value DECIMAL(10,2);
v_discount_type VARCHAR(20);
v_order_total DECIMAL(10,2);
v_new_total DECIMAL(10,2);
BEGIN
SELECT value,discount_type INTO v_discount_value, v_discount_type
FROM Discounts
WHERE code=p_discount_code
AND is_active=TRUE
AND CURRENT_DATE BETWEEN start_date AND end_date;
IF NOT FOUND THEN
RAISE EXCEPTION 'Discount % not valid', p_discount_code;
END IF;
SELECT total_amount INTO v_order_total FROM Orders WHERE order_id=p_order_id;
IF v_discount_type='percentage' THEN
v_new_total:=v_order_total*(1-v_discount_value/100);
ELSE
v_new_total:=v_order_total-v_discount_value;
END IF;
If v_new_total<0 THEN
v_new_total:=0
;
END IF;
UPDATE Orders SET total_amount=v_new_total WHERE order_id =p_order_id;
INSERT INTO
audit_log(table_name,record_id,action,changed_by)
VALUES('Orders',p_order_id,'DISCOUNT_APPLIED',current_user);
RAISE NOTICE 'Discount applied. New total: %', v_new_total;
END;
$$;


ALTER PROCEDURE public.apply_discount_to_order(IN p_order_id integer, IN p_discount_code character varying) OWNER TO postgres;

--
-- Name: check_stock_quantity(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.check_stock_quantity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
IF NEW.stock_quantity<0 THEN
RAISE EXCEPTION 'Stock quantity cannot be negative. Product ID:%', NEW.product_id;
END IF;
RETURN NEW;
END;
$$;


ALTER FUNCTION public.check_stock_quantity() OWNER TO postgres;

--
-- Name: create_partitioned_order(integer, numeric); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.create_partitioned_order(p_customer_id integer, p_total_amount numeric) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
v_order_id INTEGER;
BEGIN
SELECT nextval('order_id_seq') INTO v_order_id;
INSERT INTO orders_partitioned(
order_id,customer_id, total_amount,order_date,status
)VALUES(
v_order_id,p_customer_id,p_total_amount,CURRENT_TIMESTAMP,'pending'
);
RETURN v_order_id;
END;
$$;


ALTER FUNCTION public.create_partitioned_order(p_customer_id integer, p_total_amount numeric) OWNER TO postgres;

--
-- Name: current_user_id(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.current_user_id() RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $_$
DECLARE
v_user_id INTEGER := NULL;
BEGIN
IF current_setting('app.current_user_id', TRUE) ~ '^\d+$' THEN
v_user_id := current_setting('app.current_user_id', TRUE)::INTEGER;
END IF;
RETURN v_user_id;
END;
$_$;


ALTER FUNCTION public.current_user_id() OWNER TO postgres;

--
-- Name: gdpr_anonymise_customer(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.gdpr_anonymise_customer(p_customer_id integer) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
UPDATE Customers
SET
email='anon_' || customer_id || '@erased.example',
first_name='ANONYMISED'
,
last_name='USER',
phone=NULL,
date_of_birth=NULL,
is_active=FALSE
WHERE customer_id=p_customer_id;
UPDATE Addresses
SET
street_address='REDACTED',
city='REDACTED',
postal_code='REDACTED'
WHERE customer_id=p_customer_id;
INSERT INTO audit_log(table_name, record_id, action,changed_by)
VALUES('Customers',p_customer_id,'GDPR_ANONYMISE',current_user);
END;
$$;


ALTER FUNCTION public.gdpr_anonymise_customer(p_customer_id integer) OWNER TO postgres;

--
-- Name: get_customer_orders(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_customer_orders(p_customer_id integer) RETURNS TABLE(order_id integer, order_date timestamp without time zone, status character varying, total_amount numeric, item_count bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
RETURN QUERY
SELECT
o.order_id,
o.order_date,
o.status,
o.total_amount,
COUNT(oi.order_item_id)::BIGINT as item_count
FROM Orders o
LEFT JOIN Order_Items oi ON o.order_id=oi.order_id

WHERE o.customer_id=p_customer_id
GROUP BY o.order_id,o.order_date,o.status,o.total_amount
ORDER BY o.order_date DESC;
END;
$$;


ALTER FUNCTION public.get_customer_orders(p_customer_id integer) OWNER TO postgres;

--
-- Name: get_employee_db_role(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_employee_db_role(p_employee_id integer) RETURNS character varying
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
v_business_role VARCHAR;
BEGIN
SELECT role INTO v_business_role
FROM Employees
WHERE employee_id=p_employee_id
AND is_active=TRUE;
IF NOT FOUND THEN
RAISE EXCEPTION 'Employee % not found or inactive', p_employee_id;
END IF;
RETURN CASE v_business_role
WHEN 'support' THEN 'support_staff'
WHEN 'inventory' THEN 'inventory_manager'
WHEN 'manager' THEN 'db_admin'
WHEN 'admin' THEN 'db_admin'
ELSE 'customer_app'
END;
END;
$$;


ALTER FUNCTION public.get_employee_db_role(p_employee_id integer) OWNER TO postgres;

--
-- Name: mask_email(character varying); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.mask_email(email character varying) RETURNS character varying
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
RETURN regexp_replace(email, '(.)[^@]+(.*@.*)','\1***\2');
END;
$$;


ALTER FUNCTION public.mask_email(email character varying) OWNER TO postgres;

--
-- Name: place_order(integer, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.place_order(p_customer_id integer, p_cart_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
v_order_id INTEGER;
v_total DECIMAL(10,2);
BEGIN

SELECT SUM(p.price*ci.quantity)
INTO v_total
FROM Cart_Items ci
JOIN Products p ON ci.product_id=p.product_id
WHERE ci.cart_id=p_cart_id;

INSERT INTO Orders(customer_id,total_amount,status)
VALUES(p_customer_id,v_total,'pending')
RETURNING order_id INTO v_order_id;

INSERT INTO Order_Items (order_id,product_id,quantity,unit_price)
SELECT v_order_id,ci.product_id,ci.quantity,p.price
FROM Cart_Items ci
JOIN Products p ON ci.product_id=p.product_id
WHERE ci.cart_id=p_cart_id;

DELETE FROM Cart_Items WHERE cart_id=p_cart_id;

RETURN v_order_id;
END;
$$;


ALTER FUNCTION public.place_order(p_customer_id integer, p_cart_id integer) OWNER TO postgres;

--
-- Name: set_current_user(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.set_current_user(user_id integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
PERFORM set_config('app.current_user_id',user_id::TEXT,FALSE);
END;
$$;


ALTER FUNCTION public.set_current_user(user_id integer) OWNER TO postgres;

--
-- Name: set_order_dates(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.set_order_dates() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN

IF TG_OP = 'INSERT' THEN
NEW.order_date:=CURRENT_TIMESTAMP;
END IF;

NEW.updated_date:=CURRENT_TIMESTAMP;

RETURN NEW;
END;
$$;


ALTER FUNCTION public.set_order_dates() OWNER TO postgres;

--
-- Name: update_product_stock(integer, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.update_product_stock(p_product_id integer, p_quantity_change integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
DECLARE
v_new_stock INTEGER;
BEGIN

UPDATE Products
SET stock_quantity=GREATEST(0,stock_quantity+p_quantity_change)
WHERE product_id=p_product_id
RETURNING stock_quantity INTO v_new_stock;

RETURN FOUND;
END;
$$;


ALTER FUNCTION public.update_product_stock(p_product_id integer, p_quantity_change integer) OWNER TO postgres;

--
-- Name: update_stock_on_order(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.update_stock_on_order() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
UPDATE Products
SET stock_quantity=stock_quantity-NEW.quantity
WHERE product_id=NEW.product_id;

RETURN NEW;
END;
$$;


ALTER FUNCTION public.update_stock_on_order() OWNER TO postgres;

--
-- Name: validate_cart_quantity(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validate_cart_quantity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
v_available_stock INTEGER;
BEGIN

SELECT stock_quantity INTO v_available_stock
FROM Products
WHERE product_id=NEW.product_id;

IF NEW.quantity>v_available_stock THEN
RAISE EXCEPTION 'Cannot add % units to cart. ONLY % units available for product ID: %',
NEW.quantity,v_available_stock,NEW.product_id;
END IF;

RETURN NEW;
END;
$$;


ALTER FUNCTION public.validate_cart_quantity() OWNER TO postgres;

--
-- Name: validate_order_status(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validate_order_status() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN

IF OLD.status='delivered' AND NEW.status !='delivered' THEN
RAISE EXCEPTION 'Cannot change status from delivered';
END IF;

IF OLD.status='cancelled' AND NEW.status !='cancelled' THEN
RAISE EXCEPTION 'Cannot change status from cancelled';
END IF;

IF OLD.status = 'shipped' AND NEW.status NOT IN ('delivered','shipped') THEN
RAISE EXCEPTION 'Shipped orderss can only become delivered';
END IF;

RETURN NEW;
END;
$$;


ALTER FUNCTION public.validate_order_status() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: addresses; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.addresses (
    address_id integer NOT NULL,
    customer_id integer,
    address_type character varying(15),
    street_address character varying(255),
    city character varying(100),
    postal_code character varying(15),
    country character varying(100) DEFAULT 'UK'::character varying,
    is_default boolean DEFAULT false
);


ALTER TABLE public.addresses OWNER TO postgres;

--
-- Name: addresses_address_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.addresses_address_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.addresses_address_id_seq OWNER TO postgres;

--
-- Name: addresses_address_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.addresses_address_id_seq OWNED BY public.addresses.address_id;


--
-- Name: audit_log; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.audit_log (
    audit_id integer NOT NULL,
    table_name character varying(100),
    record_id integer,
    action character varying(15),
    old_data jsonb,
    new_data jsonb,
    changed_by character varying(100),
    changed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    ip_address inet
);


ALTER TABLE public.audit_log OWNER TO postgres;

--
-- Name: audit_log_audit_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.audit_log_audit_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.audit_log_audit_id_seq OWNER TO postgres;

--
-- Name: audit_log_audit_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.audit_log_audit_id_seq OWNED BY public.audit_log.audit_id;


--
-- Name: cart_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.cart_items (
    cart_item_id integer NOT NULL,
    cart_id integer,
    product_id integer,
    quantity integer NOT NULL,
    added_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT cart_items_quantity_check CHECK ((quantity > 0))
);


ALTER TABLE public.cart_items OWNER TO postgres;

--
-- Name: cart_items_cart_item_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.cart_items_cart_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.cart_items_cart_item_id_seq OWNER TO postgres;

--
-- Name: cart_items_cart_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.cart_items_cart_item_id_seq OWNED BY public.cart_items.cart_item_id;


--
-- Name: categories; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.categories (
    category_id integer NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    parent_category_id integer,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.categories OWNER TO postgres;

--
-- Name: categories_category_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.categories_category_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.categories_category_id_seq OWNER TO postgres;

--
-- Name: categories_category_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.categories_category_id_seq OWNED BY public.categories.category_id;


--
-- Name: customers; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.customers (
    customer_id integer NOT NULL,
    email character varying(255) NOT NULL,
    password_hash character varying(255) NOT NULL,
    first_name character varying(100),
    last_name character varying(100),
    phone character varying(15),
    date_of_birth date,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    is_active boolean DEFAULT true,
    gdpr_consent boolean DEFAULT false
);


ALTER TABLE public.customers OWNER TO postgres;

--
-- Name: customers_customer_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.customers_customer_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.customers_customer_id_seq OWNER TO postgres;

--
-- Name: customers_customer_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.customers_customer_id_seq OWNED BY public.customers.customer_id;


--
-- Name: discounts; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.discounts (
    discount_id integer NOT NULL,
    code character varying(50) NOT NULL,
    description text,
    discount_type character varying(20),
    value numeric(10,2) NOT NULL,
    min_order_amount numeric(10,2) DEFAULT 0,
    start_date date NOT NULL,
    end_date date NOT NULL,
    max_uses integer,
    current_uses integer DEFAULT 0,
    is_active boolean DEFAULT true,
    CONSTRAINT chk_discount_values CHECK (((((discount_type)::text = 'percentage'::text) AND ((value >= (0)::numeric) AND (value <= (100)::numeric))) OR (((discount_type)::text = 'fixed_amount'::text) AND (value >= (0)::numeric)))),
    CONSTRAINT discounts_check CHECK ((end_date >= start_date)),
    CONSTRAINT discounts_value_check CHECK ((value >= (0)::numeric))
);


ALTER TABLE public.discounts OWNER TO postgres;

--
-- Name: discounts_discount_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.discounts_discount_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.discounts_discount_id_seq OWNER TO postgres;

--
-- Name: discounts_discount_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.discounts_discount_id_seq OWNED BY public.discounts.discount_id;


--
-- Name: employees; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.employees (
    employee_id integer NOT NULL,
    user_id character varying(50) NOT NULL,
    email character varying(255) NOT NULL,
    first_name character varying(100),
    last_name character varying(100),
    role character varying(25),
    department character varying(50),
    hire_date date DEFAULT CURRENT_DATE,
    password_hash character varying(255) NOT NULL,
    last_login timestamp without time zone,
    is_active boolean DEFAULT true,
    CONSTRAINT chk_employee_role CHECK (((role)::text = ANY ((ARRAY['manager'::character varying, 'support'::character varying, 'inventory'::character varying, 'admin'::character varying])::text[])))
);


ALTER TABLE public.employees OWNER TO postgres;

--
-- Name: employees_employee_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.employees_employee_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.employees_employee_id_seq OWNER TO postgres;

--
-- Name: employees_employee_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.employees_employee_id_seq OWNED BY public.employees.employee_id;


--
-- Name: login_attempts; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.login_attempts (
    attempt_id integer NOT NULL,
    email character varying(255) NOT NULL,
    ip_address inet,
    attempt_time timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    success boolean,
    failure_reason text
);


ALTER TABLE public.login_attempts OWNER TO postgres;

--
-- Name: login_attempts_attempt_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.login_attempts_attempt_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.login_attempts_attempt_id_seq OWNER TO postgres;

--
-- Name: login_attempts_attempt_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.login_attempts_attempt_id_seq OWNED BY public.login_attempts.attempt_id;


--
-- Name: order_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.order_id_seq
    START WITH 1000
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.order_id_seq OWNER TO postgres;

--
-- Name: order_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.order_items (
    order_item_id integer NOT NULL,
    order_id integer,
    product_id integer,
    quantity integer NOT NULL,
    unit_price numeric(10,2) NOT NULL,
    subtotal numeric(10,2) GENERATED ALWAYS AS (((quantity)::numeric * unit_price)) STORED,
    discount_applied numeric(10,2) DEFAULT 0,
    CONSTRAINT order_items_quantity_check CHECK ((quantity > 0)),
    CONSTRAINT order_items_unit_price_check CHECK ((unit_price >= (0)::numeric))
);


ALTER TABLE public.order_items OWNER TO postgres;

--
-- Name: order_items_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.order_items_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.order_items_order_item_id_seq OWNER TO postgres;

--
-- Name: order_items_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.order_items_order_item_id_seq OWNED BY public.order_items.order_item_id;


--
-- Name: orders; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orders (
    order_id integer NOT NULL,
    customer_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    status character varying(20) DEFAULT 'pending'::character varying,
    total_amount numeric(10,2) NOT NULL,
    shipping_address_id integer,
    billing_address_id integer,
    payment_method character varying(50),
    notes text,
    estimated_delivery date,
    updated_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_order_status CHECK (((status)::text = ANY ((ARRAY['pending'::character varying, 'processing'::character varying, 'shipped'::character varying, 'delivered'::character varying, 'cancelled'::character varying, 'refunded'::character varying])::text[]))),
    CONSTRAINT orders_total_amount_check CHECK ((total_amount >= (0)::numeric))
);


ALTER TABLE public.orders OWNER TO postgres;

--
-- Name: orders_partitioned; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orders_partitioned (
    order_id integer NOT NULL,
    customer_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    status character varying(20) DEFAULT 'pending'::character varying,
    total_amount numeric(10,2) NOT NULL,
    shipping_address_id integer,
    billing_address_id integer,
    payment_method character varying(50),
    notes text,
    estimated_delivery date,
    updated_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT orders_partitioned_total_amount_check CHECK ((total_amount >= (0)::numeric))
)
PARTITION BY RANGE (order_date);


ALTER TABLE public.orders_partitioned OWNER TO postgres;

--
-- Name: orders_2024; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orders_2024 (
    order_id integer CONSTRAINT orders_partitioned_order_id_not_null NOT NULL,
    customer_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP CONSTRAINT orders_partitioned_order_date_not_null NOT NULL,
    status character varying(20) DEFAULT 'pending'::character varying,
    total_amount numeric(10,2) CONSTRAINT orders_partitioned_total_amount_not_null NOT NULL,
    shipping_address_id integer,
    billing_address_id integer,
    payment_method character varying(50),
    notes text,
    estimated_delivery date,
    updated_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT orders_partitioned_total_amount_check CHECK ((total_amount >= (0)::numeric))
);


ALTER TABLE public.orders_2024 OWNER TO postgres;

--
-- Name: orders_2025; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orders_2025 (
    order_id integer CONSTRAINT orders_partitioned_order_id_not_null NOT NULL,
    customer_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP CONSTRAINT orders_partitioned_order_date_not_null NOT NULL,
    status character varying(20) DEFAULT 'pending'::character varying,
    total_amount numeric(10,2) CONSTRAINT orders_partitioned_total_amount_not_null NOT NULL,
    shipping_address_id integer,
    billing_address_id integer,
    payment_method character varying(50),
    notes text,
    estimated_delivery date,
    updated_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT orders_partitioned_total_amount_check CHECK ((total_amount >= (0)::numeric))
);


ALTER TABLE public.orders_2025 OWNER TO postgres;

--
-- Name: orders_2026; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orders_2026 (
    order_id integer CONSTRAINT orders_partitioned_order_id_not_null NOT NULL,
    customer_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP CONSTRAINT orders_partitioned_order_date_not_null NOT NULL,
    status character varying(20) DEFAULT 'pending'::character varying,
    total_amount numeric(10,2) CONSTRAINT orders_partitioned_total_amount_not_null NOT NULL,
    shipping_address_id integer,
    billing_address_id integer,
    payment_method character varying(50),
    notes text,
    estimated_delivery date,
    updated_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT orders_partitioned_total_amount_check CHECK ((total_amount >= (0)::numeric))
);


ALTER TABLE public.orders_2026 OWNER TO postgres;

--
-- Name: orders_order_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.orders_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.orders_order_id_seq OWNER TO postgres;

--
-- Name: orders_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.orders_order_id_seq OWNED BY public.orders.order_id;


--
-- Name: payments; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payments (
    payment_id integer NOT NULL,
    order_id integer NOT NULL,
    amount numeric(10,2) NOT NULL,
    payment_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    payment_method character varying(50),
    transaction_id character varying(100),
    status character varying(20) DEFAULT 'pending'::character varying,
    card_last_four character(4),
    CONSTRAINT payments_amount_check CHECK ((amount >= (0)::numeric))
);


ALTER TABLE public.payments OWNER TO postgres;

--
-- Name: payments_payment_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.payments_payment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.payments_payment_id_seq OWNER TO postgres;

--
-- Name: payments_payment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.payments_payment_id_seq OWNED BY public.payments.payment_id;


--
-- Name: products; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.products (
    product_id integer NOT NULL,
    category_id integer,
    name character varying(255) NOT NULL,
    description text,
    price numeric(10,2) NOT NULL,
    cost_price numeric(10,2) NOT NULL,
    sku character varying(100) NOT NULL,
    stock_quantity integer DEFAULT 0,
    reorder_level integer DEFAULT 10,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    weight_kg numeric(5,2) DEFAULT 0.00,
    is_active boolean DEFAULT true,
    CONSTRAINT products_cost_price_check CHECK ((cost_price >= (0)::numeric)),
    CONSTRAINT products_price_check CHECK ((price >= (0)::numeric)),
    CONSTRAINT products_reorder_level_check CHECK ((reorder_level >= 0)),
    CONSTRAINT products_stock_quantity_check CHECK ((stock_quantity >= 0)),
    CONSTRAINT products_weight_kg_check CHECK ((weight_kg >= (0)::numeric))
);


ALTER TABLE public.products OWNER TO postgres;

--
-- Name: products_product_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.products_product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.products_product_id_seq OWNER TO postgres;

--
-- Name: products_product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.products_product_id_seq OWNED BY public.products.product_id;


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.reviews (
    review_id integer NOT NULL,
    product_id integer,
    customer_id integer,
    rating integer NOT NULL,
    comment text,
    review_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    is_approved boolean DEFAULT false,
    helpful_count integer DEFAULT 0,
    CONSTRAINT reviews_rating_check CHECK (((rating <= 5) AND (rating >= 1)))
);


ALTER TABLE public.reviews OWNER TO postgres;

--
-- Name: reviews_review_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.reviews_review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.reviews_review_id_seq OWNER TO postgres;

--
-- Name: reviews_review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.reviews_review_id_seq OWNED BY public.reviews.review_id;


--
-- Name: shipping; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.shipping (
    shipping_id integer NOT NULL,
    order_id integer NOT NULL,
    carrier character varying(50),
    tracking_number character varying(100),
    shipped_date timestamp without time zone,
    estimated_delivery date,
    actual_delivery timestamp without time zone,
    shipping_cost numeric(6,2) NOT NULL,
    status character varying(30) DEFAULT 'pending'::character varying,
    CONSTRAINT chk_shipping_status CHECK (((status)::text = ANY ((ARRAY['pending'::character varying, 'shipped'::character varying, 'in_transit'::character varying, 'delivered'::character varying, 'delayed'::character varying, 'lost'::character varying])::text[]))),
    CONSTRAINT shipping_shipping_cost_check CHECK ((shipping_cost >= (0)::numeric))
);


ALTER TABLE public.shipping OWNER TO postgres;

--
-- Name: shipping_shipping_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.shipping_shipping_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.shipping_shipping_id_seq OWNER TO postgres;

--
-- Name: shipping_shipping_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.shipping_shipping_id_seq OWNED BY public.shipping.shipping_id;


--
-- Name: shopping_carts; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.shopping_carts (
    cart_id integer NOT NULL,
    customer_id integer NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    session_id character varying(100)
);


ALTER TABLE public.shopping_carts OWNER TO postgres;

--
-- Name: shopping_carts_cart_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.shopping_carts_cart_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.shopping_carts_cart_id_seq OWNER TO postgres;

--
-- Name: shopping_carts_cart_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.shopping_carts_cart_id_seq OWNED BY public.shopping_carts.cart_id;


--
-- Name: user_sessions; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.user_sessions (
    session_id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id integer NOT NULL,
    user_type character varying(20) NOT NULL,
    ip_address inet,
    user_agent text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    expires_at timestamp without time zone NOT NULL,
    is_active boolean DEFAULT true
);


ALTER TABLE public.user_sessions OWNER TO postgres;

--
-- Name: vw_customer_orders; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.vw_customer_orders AS
 SELECT order_id,
    customer_id,
    order_date,
    status,
    total_amount,
    shipping_address_id,
    billing_address_id,
    payment_method,
    notes,
    estimated_delivery
   FROM public.orders
  WHERE (customer_id IS NOT NULL);


ALTER VIEW public.vw_customer_orders OWNER TO postgres;

--
-- Name: vw_masked_customers; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.vw_masked_customers AS
 SELECT customer_id,
    public.mask_email(email) AS masked_email,
    first_name,
    last_name,
    created_at
   FROM public.customers;


ALTER VIEW public.vw_masked_customers OWNER TO postgres;

--
-- Name: vw_public_products; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.vw_public_products AS
 SELECT product_id,
    name,
    description,
    price,
    sku,
    stock_quantity
   FROM public.products
  WHERE ((is_active = true) AND (stock_quantity > 0));


ALTER VIEW public.vw_public_products OWNER TO postgres;

--
-- Name: vw_support; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.vw_support AS
 SELECT o.order_id,
    o.order_date,
    o.status,
    c.email,
    c.first_name,
    c.last_name,
    count(oi.order_item_id) AS item_count
   FROM ((public.orders o
     JOIN public.customers c ON ((o.customer_id = c.customer_id)))
     LEFT JOIN public.order_items oi ON ((o.order_id = oi.order_id)))
  GROUP BY o.order_id, o.order_date, o.status, c.email, c.first_name, c.last_name;


ALTER VIEW public.vw_support OWNER TO postgres;

--
-- Name: wishlist; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.wishlist (
    wishlist_id integer NOT NULL,
    customer_id integer NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    name character varying(100) DEFAULT 'My Wishlist'::character varying,
    is_public boolean DEFAULT false
);


ALTER TABLE public.wishlist OWNER TO postgres;

--
-- Name: wishlist_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.wishlist_items (
    wishlist_item_id integer NOT NULL,
    wishlist_id integer,
    product_id integer,
    added_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    notes text
);


ALTER TABLE public.wishlist_items OWNER TO postgres;

--
-- Name: wishlist_items_wishlist_item_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.wishlist_items_wishlist_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.wishlist_items_wishlist_item_id_seq OWNER TO postgres;

--
-- Name: wishlist_items_wishlist_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.wishlist_items_wishlist_item_id_seq OWNED BY public.wishlist_items.wishlist_item_id;


--
-- Name: wishlist_wishlist_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.wishlist_wishlist_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.wishlist_wishlist_id_seq OWNER TO postgres;

--
-- Name: wishlist_wishlist_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.wishlist_wishlist_id_seq OWNED BY public.wishlist.wishlist_id;


--
-- Name: orders_2024; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_partitioned ATTACH PARTITION public.orders_2024 FOR VALUES FROM ('2024-01-01 00:00:00') TO ('2025-01-01 00:00:00');


--
-- Name: orders_2025; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_partitioned ATTACH PARTITION public.orders_2025 FOR VALUES FROM ('2025-01-01 00:00:00') TO ('2026-01-01 00:00:00');


--
-- Name: orders_2026; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_partitioned ATTACH PARTITION public.orders_2026 FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2027-01-01 00:00:00');


--
-- Name: addresses address_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses ALTER COLUMN address_id SET DEFAULT nextval('public.addresses_address_id_seq'::regclass);


--
-- Name: audit_log audit_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.audit_log ALTER COLUMN audit_id SET DEFAULT nextval('public.audit_log_audit_id_seq'::regclass);


--
-- Name: cart_items cart_item_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items ALTER COLUMN cart_item_id SET DEFAULT nextval('public.cart_items_cart_item_id_seq'::regclass);


--
-- Name: categories category_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories ALTER COLUMN category_id SET DEFAULT nextval('public.categories_category_id_seq'::regclass);


--
-- Name: customers customer_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customers ALTER COLUMN customer_id SET DEFAULT nextval('public.customers_customer_id_seq'::regclass);


--
-- Name: discounts discount_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.discounts ALTER COLUMN discount_id SET DEFAULT nextval('public.discounts_discount_id_seq'::regclass);


--
-- Name: employees employee_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees ALTER COLUMN employee_id SET DEFAULT nextval('public.employees_employee_id_seq'::regclass);


--
-- Name: login_attempts attempt_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.login_attempts ALTER COLUMN attempt_id SET DEFAULT nextval('public.login_attempts_attempt_id_seq'::regclass);


--
-- Name: order_items order_item_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items ALTER COLUMN order_item_id SET DEFAULT nextval('public.order_items_order_item_id_seq'::regclass);


--
-- Name: orders order_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders ALTER COLUMN order_id SET DEFAULT nextval('public.orders_order_id_seq'::regclass);


--
-- Name: payments payment_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments ALTER COLUMN payment_id SET DEFAULT nextval('public.payments_payment_id_seq'::regclass);


--
-- Name: products product_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products ALTER COLUMN product_id SET DEFAULT nextval('public.products_product_id_seq'::regclass);


--
-- Name: reviews review_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews ALTER COLUMN review_id SET DEFAULT nextval('public.reviews_review_id_seq'::regclass);


--
-- Name: shipping shipping_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shipping ALTER COLUMN shipping_id SET DEFAULT nextval('public.shipping_shipping_id_seq'::regclass);


--
-- Name: shopping_carts cart_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shopping_carts ALTER COLUMN cart_id SET DEFAULT nextval('public.shopping_carts_cart_id_seq'::regclass);


--
-- Name: wishlist wishlist_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist ALTER COLUMN wishlist_id SET DEFAULT nextval('public.wishlist_wishlist_id_seq'::regclass);


--
-- Name: wishlist_items wishlist_item_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items ALTER COLUMN wishlist_item_id SET DEFAULT nextval('public.wishlist_items_wishlist_item_id_seq'::regclass);


--
-- Name: addresses addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_pkey PRIMARY KEY (address_id);


--
-- Name: audit_log audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.audit_log
    ADD CONSTRAINT audit_log_pkey PRIMARY KEY (audit_id);


--
-- Name: cart_items cart_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_pkey PRIMARY KEY (cart_item_id);


--
-- Name: categories categories_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_name_key UNIQUE (name);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (category_id);


--
-- Name: customers customers_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_email_key UNIQUE (email);


--
-- Name: customers customers_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_pkey PRIMARY KEY (customer_id);


--
-- Name: discounts discounts_code_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.discounts
    ADD CONSTRAINT discounts_code_key UNIQUE (code);


--
-- Name: discounts discounts_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.discounts
    ADD CONSTRAINT discounts_pkey PRIMARY KEY (discount_id);


--
-- Name: employees employees_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_email_key UNIQUE (email);


--
-- Name: employees employees_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_pkey PRIMARY KEY (employee_id);


--
-- Name: employees employees_user_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_user_id_key UNIQUE (user_id);


--
-- Name: login_attempts login_attempts_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.login_attempts
    ADD CONSTRAINT login_attempts_pkey PRIMARY KEY (attempt_id);


--
-- Name: order_items order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_pkey PRIMARY KEY (order_item_id);


--
-- Name: orders_partitioned orders_partitioned_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_partitioned
    ADD CONSTRAINT orders_partitioned_pkey PRIMARY KEY (order_id, order_date);


--
-- Name: orders_2024 orders_2024_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_2024
    ADD CONSTRAINT orders_2024_pkey PRIMARY KEY (order_id, order_date);


--
-- Name: orders_2025 orders_2025_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_2025
    ADD CONSTRAINT orders_2025_pkey PRIMARY KEY (order_id, order_date);


--
-- Name: orders_2026 orders_2026_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders_2026
    ADD CONSTRAINT orders_2026_pkey PRIMARY KEY (order_id, order_date);


--
-- Name: orders orders_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_pkey PRIMARY KEY (order_id);


--
-- Name: payments payments_order_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_key UNIQUE (order_id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (payment_id);


--
-- Name: payments payments_transaction_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_transaction_id_key UNIQUE (transaction_id);


--
-- Name: products products_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_pkey PRIMARY KEY (product_id);


--
-- Name: products products_sku_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_sku_key UNIQUE (sku);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (review_id);


--
-- Name: shipping shipping_order_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shipping
    ADD CONSTRAINT shipping_order_id_key UNIQUE (order_id);


--
-- Name: shipping shipping_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shipping
    ADD CONSTRAINT shipping_pkey PRIMARY KEY (shipping_id);


--
-- Name: shopping_carts shopping_carts_customer_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shopping_carts
    ADD CONSTRAINT shopping_carts_customer_id_key UNIQUE (customer_id);


--
-- Name: shopping_carts shopping_carts_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shopping_carts
    ADD CONSTRAINT shopping_carts_pkey PRIMARY KEY (cart_id);


--
-- Name: user_sessions user_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_sessions
    ADD CONSTRAINT user_sessions_pkey PRIMARY KEY (session_id);


--
-- Name: wishlist wishlist_customer_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist
    ADD CONSTRAINT wishlist_customer_id_key UNIQUE (customer_id);


--
-- Name: wishlist_items wishlist_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT wishlist_items_pkey PRIMARY KEY (wishlist_item_id);


--
-- Name: wishlist_items wishlist_items_wishlist_id_product_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT wishlist_items_wishlist_id_product_id_key UNIQUE (wishlist_id, product_id);


--
-- Name: wishlist wishlist_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist
    ADD CONSTRAINT wishlist_pkey PRIMARY KEY (wishlist_id);


--
-- Name: idx_customers_email; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX idx_customers_email ON public.customers USING btree (email);


--
-- Name: idx_order_items_order; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_order_items_order ON public.order_items USING btree (order_id);


--
-- Name: idx_orders_customer; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_orders_customer ON public.orders USING btree (customer_id);


--
-- Name: idx_orders_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_orders_date ON public.orders USING btree (order_date);


--
-- Name: idx_orders_status; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_orders_status ON public.orders USING btree (status);


--
-- Name: idx_payments_order; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_payments_order ON public.payments USING btree (order_id);


--
-- Name: idx_products_category; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_products_category ON public.products USING btree (category_id);


--
-- Name: idx_products_stock_alert; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_products_stock_alert ON public.products USING btree (product_id) WHERE (stock_quantity < 5);


--
-- Name: idx_reviews_product; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_reviews_product ON public.reviews USING btree (product_id);


--
-- Name: idx_reviews_rating; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_reviews_rating ON public.reviews USING btree (rating);


--
-- Name: orders_2024_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.orders_partitioned_pkey ATTACH PARTITION public.orders_2024_pkey;


--
-- Name: orders_2025_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.orders_partitioned_pkey ATTACH PARTITION public.orders_2025_pkey;


--
-- Name: orders_2026_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.orders_partitioned_pkey ATTACH PARTITION public.orders_2026_pkey;


--
-- Name: cart_items cart_items_validate_quantity; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER cart_items_validate_quantity BEFORE INSERT OR UPDATE OF quantity ON public.cart_items FOR EACH ROW EXECUTE FUNCTION public.validate_cart_quantity();


--
-- Name: order_items order_items_update_stock; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER order_items_update_stock AFTER INSERT ON public.order_items FOR EACH ROW EXECUTE FUNCTION public.update_stock_on_order();


--
-- Name: orders orders_set_dates; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER orders_set_dates BEFORE INSERT OR UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_order_dates();


--
-- Name: orders orders_validate_status; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER orders_validate_status BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.validate_order_status();


--
-- Name: products products_stock_check; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER products_stock_check BEFORE UPDATE OF stock_quantity ON public.products FOR EACH ROW EXECUTE FUNCTION public.check_stock_quantity();


--
-- Name: addresses addresses_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id);


--
-- Name: cart_items cart_items_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.shopping_carts(cart_id) ON DELETE CASCADE;


--
-- Name: cart_items cart_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(product_id);


--
-- Name: categories categories_parent_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_parent_category_id_fkey FOREIGN KEY (parent_category_id) REFERENCES public.categories(category_id);


--
-- Name: addresses fk_addresses_customer; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT fk_addresses_customer FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id) ON DELETE CASCADE;


--
-- Name: cart_items fk_cart_items_cart; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT fk_cart_items_cart FOREIGN KEY (cart_id) REFERENCES public.shopping_carts(cart_id) ON DELETE CASCADE;


--
-- Name: cart_items fk_cart_items_product; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT fk_cart_items_product FOREIGN KEY (product_id) REFERENCES public.products(product_id) ON DELETE CASCADE;


--
-- Name: categories fk_categories_parent; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT fk_categories_parent FOREIGN KEY (parent_category_id) REFERENCES public.categories(category_id) ON DELETE SET NULL;


--
-- Name: order_items fk_order_items_order; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT fk_order_items_order FOREIGN KEY (order_id) REFERENCES public.orders(order_id) ON DELETE CASCADE;


--
-- Name: order_items fk_order_items_product; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT fk_order_items_product FOREIGN KEY (product_id) REFERENCES public.products(product_id) ON DELETE RESTRICT;


--
-- Name: orders fk_orders_billing_address; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_orders_billing_address FOREIGN KEY (billing_address_id) REFERENCES public.addresses(address_id);


--
-- Name: orders fk_orders_customer; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id) ON DELETE RESTRICT;


--
-- Name: orders fk_orders_shipping_address; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_orders_shipping_address FOREIGN KEY (shipping_address_id) REFERENCES public.addresses(address_id);


--
-- Name: payments fk_payments_order; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES public.orders(order_id) ON DELETE CASCADE;


--
-- Name: products fk_products_category; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT fk_products_category FOREIGN KEY (category_id) REFERENCES public.categories(category_id) ON DELETE SET NULL;


--
-- Name: reviews fk_reviews_customer; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_reviews_customer FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id) ON DELETE SET NULL;


--
-- Name: reviews fk_reviews_product; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_reviews_product FOREIGN KEY (product_id) REFERENCES public.products(product_id) ON DELETE CASCADE;


--
-- Name: shipping fk_shipping_order; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shipping
    ADD CONSTRAINT fk_shipping_order FOREIGN KEY (order_id) REFERENCES public.orders(order_id) ON DELETE CASCADE;


--
-- Name: shopping_carts fk_shopping_carts_customer; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shopping_carts
    ADD CONSTRAINT fk_shopping_carts_customer FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id) ON DELETE CASCADE;


--
-- Name: wishlist fk_wishlist_customer; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist
    ADD CONSTRAINT fk_wishlist_customer FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id) ON DELETE CASCADE;


--
-- Name: wishlist_items fk_wishlist_items_product; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT fk_wishlist_items_product FOREIGN KEY (product_id) REFERENCES public.products(product_id) ON DELETE CASCADE;


--
-- Name: wishlist_items fk_wishlist_items_wishlist; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT fk_wishlist_items_wishlist FOREIGN KEY (wishlist_id) REFERENCES public.wishlist(wishlist_id) ON DELETE CASCADE;


--
-- Name: order_items order_items_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(order_id) ON DELETE CASCADE;


--
-- Name: order_items order_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(product_id);


--
-- Name: orders orders_billing_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_billing_address_id_fkey FOREIGN KEY (billing_address_id) REFERENCES public.addresses(address_id);


--
-- Name: orders orders_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id);


--
-- Name: orders orders_shipping_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_shipping_address_id_fkey FOREIGN KEY (shipping_address_id) REFERENCES public.addresses(address_id);


--
-- Name: payments payments_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(order_id);


--
-- Name: products products_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(category_id);


--
-- Name: reviews reviews_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id);


--
-- Name: reviews reviews_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(product_id);


--
-- Name: shipping shipping_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shipping
    ADD CONSTRAINT shipping_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(order_id);


--
-- Name: shopping_carts shopping_carts_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.shopping_carts
    ADD CONSTRAINT shopping_carts_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id);


--
-- Name: wishlist wishlist_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist
    ADD CONSTRAINT wishlist_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customers(customer_id);


--
-- Name: wishlist_items wishlist_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT wishlist_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(product_id);


--
-- Name: wishlist_items wishlist_items_wishlist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.wishlist_items
    ADD CONSTRAINT wishlist_items_wishlist_id_fkey FOREIGN KEY (wishlist_id) REFERENCES public.wishlist(wishlist_id) ON DELETE CASCADE;


--
-- Name: customers; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;

--
-- Name: customers customers_own_data; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY customers_own_data ON public.customers USING ((customer_id = public.current_user_id()));


--
-- Name: orders customers_own_orders; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY customers_own_orders ON public.orders USING ((customer_id = public.current_user_id()));


--
-- Name: orders; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT CREATE ON SCHEMA public TO db_admin;


--
-- Name: FUNCTION current_user_id(); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.current_user_id() TO db_admin;


--
-- Name: FUNCTION get_customer_orders(p_customer_id integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.get_customer_orders(p_customer_id integer) TO customer_app;
GRANT ALL ON FUNCTION public.get_customer_orders(p_customer_id integer) TO db_admin;


--
-- Name: FUNCTION place_order(p_customer_id integer, p_cart_id integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.place_order(p_customer_id integer, p_cart_id integer) TO customer_app;
GRANT ALL ON FUNCTION public.place_order(p_customer_id integer, p_cart_id integer) TO db_admin;


--
-- Name: FUNCTION set_current_user(user_id integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.set_current_user(user_id integer) TO db_admin;


--
-- Name: FUNCTION update_product_stock(p_product_id integer, p_quantity_change integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.update_product_stock(p_product_id integer, p_quantity_change integer) TO inventory_manager;
GRANT ALL ON FUNCTION public.update_product_stock(p_product_id integer, p_quantity_change integer) TO db_admin;


--
-- Name: TABLE addresses; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.addresses TO db_admin;
GRANT SELECT ON TABLE public.addresses TO customer_app;
GRANT SELECT ON TABLE public.addresses TO support_staff;


--
-- Name: SEQUENCE addresses_address_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.addresses_address_id_seq TO db_admin;


--
-- Name: TABLE cart_items; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.cart_items TO customer_app;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.cart_items TO db_admin;


--
-- Name: SEQUENCE cart_items_cart_item_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.cart_items_cart_item_id_seq TO db_admin;


--
-- Name: TABLE categories; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.categories TO customer_app;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.categories TO db_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE public.categories TO inventory_manager;


--
-- Name: SEQUENCE categories_category_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.categories_category_id_seq TO db_admin;


--
-- Name: TABLE customers; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.customers TO support_staff;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.customers TO db_admin;


--
-- Name: SEQUENCE customers_customer_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.customers_customer_id_seq TO db_admin;


--
-- Name: TABLE discounts; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.discounts TO db_admin;
GRANT SELECT ON TABLE public.discounts TO support_staff;


--
-- Name: SEQUENCE discounts_discount_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.discounts_discount_id_seq TO db_admin;


--
-- Name: TABLE employees; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.employees TO db_admin;


--
-- Name: SEQUENCE employees_employee_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.employees_employee_id_seq TO db_admin;


--
-- Name: TABLE login_attempts; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.login_attempts TO db_admin;


--
-- Name: SEQUENCE login_attempts_attempt_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.login_attempts_attempt_id_seq TO db_admin;


--
-- Name: TABLE order_items; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.order_items TO support_staff;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.order_items TO db_admin;
GRANT INSERT ON TABLE public.order_items TO customer_app;


--
-- Name: SEQUENCE order_items_order_item_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.order_items_order_item_id_seq TO db_admin;


--
-- Name: TABLE orders; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.orders TO support_staff;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.orders TO db_admin;
GRANT INSERT ON TABLE public.orders TO customer_app;


--
-- Name: COLUMN orders.status; Type: ACL; Schema: public; Owner: postgres
--

GRANT UPDATE(status) ON TABLE public.orders TO support_staff;


--
-- Name: SEQUENCE orders_order_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.orders_order_id_seq TO db_admin;


--
-- Name: TABLE payments; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.payments TO db_admin;
GRANT SELECT ON TABLE public.payments TO customer_app;
GRANT SELECT ON TABLE public.payments TO support_staff;


--
-- Name: SEQUENCE payments_payment_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.payments_payment_id_seq TO db_admin;


--
-- Name: TABLE products; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.products TO inventory_manager;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.products TO db_admin;
GRANT SELECT ON TABLE public.products TO customer_app;


--
-- Name: COLUMN products.stock_quantity; Type: ACL; Schema: public; Owner: postgres
--

GRANT UPDATE(stock_quantity) ON TABLE public.products TO inventory_manager;


--
-- Name: COLUMN products.reorder_level; Type: ACL; Schema: public; Owner: postgres
--

GRANT UPDATE(reorder_level) ON TABLE public.products TO inventory_manager;


--
-- Name: SEQUENCE products_product_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.products_product_id_seq TO db_admin;


--
-- Name: TABLE reviews; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.reviews TO db_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE public.reviews TO customer_app;


--
-- Name: SEQUENCE reviews_review_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.reviews_review_id_seq TO db_admin;


--
-- Name: TABLE shipping; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.shipping TO db_admin;
GRANT SELECT ON TABLE public.shipping TO customer_app;
GRANT SELECT ON TABLE public.shipping TO support_staff;


--
-- Name: COLUMN shipping.tracking_number; Type: ACL; Schema: public; Owner: postgres
--

GRANT UPDATE(tracking_number) ON TABLE public.shipping TO support_staff;


--
-- Name: COLUMN shipping.status; Type: ACL; Schema: public; Owner: postgres
--

GRANT UPDATE(status) ON TABLE public.shipping TO support_staff;


--
-- Name: SEQUENCE shipping_shipping_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.shipping_shipping_id_seq TO db_admin;


--
-- Name: TABLE shopping_carts; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,UPDATE ON TABLE public.shopping_carts TO customer_app;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.shopping_carts TO db_admin;


--
-- Name: SEQUENCE shopping_carts_cart_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.shopping_carts_cart_id_seq TO db_admin;


--
-- Name: TABLE user_sessions; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.user_sessions TO db_admin;


--
-- Name: TABLE vw_customer_orders; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.vw_customer_orders TO customer_app;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.vw_customer_orders TO db_admin;


--
-- Name: TABLE vw_public_products; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.vw_public_products TO customer_app;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.vw_public_products TO db_admin;


--
-- Name: TABLE vw_support; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT ON TABLE public.vw_support TO support_staff;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.vw_support TO db_admin;


--
-- Name: TABLE wishlist; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.wishlist TO db_admin;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.wishlist TO customer_app;


--
-- Name: TABLE wishlist_items; Type: ACL; Schema: public; Owner: postgres
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.wishlist_items TO db_admin;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.wishlist_items TO customer_app;


--
-- Name: SEQUENCE wishlist_items_wishlist_item_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.wishlist_items_wishlist_item_id_seq TO db_admin;


--
-- Name: SEQUENCE wishlist_wishlist_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT USAGE ON SEQUENCE public.wishlist_wishlist_id_seq TO db_admin;


--
-- PostgreSQL database dump complete
--

\unrestrict fc80MbcakH9VS1rOcWVL2OgVshecqaIeeA4UJvQmCeNNTewBmdW6Lb5gvgenYxA

