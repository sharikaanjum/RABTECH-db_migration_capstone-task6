BEGIN;

-- Start clean. This also clears the earlier test rows and the audit log.
TRUNCATE order_item, orders, product, customer, audit_log RESTART IDENTITY CASCADE;

-- Bulk-loading seed data is not user activity, so switch the audit triggers off for now
ALTER TABLE customer DISABLE TRIGGER trg_audit_customer;
ALTER TABLE product  DISABLE TRIGGER trg_audit_product;
ALTER TABLE orders   DISABLE TRIGGER trg_audit_orders;

SELECT setseed(0.42);

-- 2,000 customers in 8 cities
INSERT INTO customer (full_name, email, city)
SELECT 'Customer ' || g,
       'customer' || g || '@example.com',
       (ARRAY['Chennai','Mumbai','Delhi','Bengaluru',
              'Hyderabad','Kochi','Pune','Kolkata'])[1 + g % 8]
FROM generate_series(1, 2000) AS g;

-- 20 products
INSERT INTO product (product_name, unit_price, stock)
SELECT 'Product ' || g, (100 + g * 250)::numeric(10,2), 5000
FROM generate_series(1, 20) AS g;

-- 60,000 orders spread over 2026; about 3% cancelled
INSERT INTO orders (customer_id, order_date, status)
SELECT 1 + floor(random() * 2000)::int,
       DATE '2026-01-01' + floor(random() * 350)::int,
       CASE WHEN s.r < 0.03 THEN 'cancelled'
            WHEN s.r < 0.10 THEN 'shipped'
            ELSE 'delivered' END
FROM (SELECT random() AS r FROM generate_series(1, 60000)) AS s;

-- Two different random products on every order
INSERT INTO order_item (order_id, product_id, quantity, unit_price)
SELECT o.order_id, p.product_id, 1 + floor(random() * 5)::int, p.unit_price
FROM orders o
CROSS JOIN LATERAL (
    SELECT product_id, unit_price FROM product ORDER BY random() LIMIT 2
) AS p;

ALTER TABLE customer ENABLE TRIGGER trg_audit_customer;
ALTER TABLE product  ENABLE TRIGGER trg_audit_product;
ALTER TABLE orders   ENABLE TRIGGER trg_audit_orders;

ANALYZE;

COMMIT;
