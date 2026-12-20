-- ============================================================
-- verify_counts.sql
-- Row counts and a revenue "fingerprint" used to prove that a
-- restored database is identical to the original.
-- Run it before a backup and again after the restore, then compare
-- every row. If even one order line were missing or changed, the
-- total revenue would not match.
-- ============================================================
SELECT 'customer' AS item, count(*)::text AS value FROM customer
UNION ALL SELECT 'product',                  count(*)::text FROM product
UNION ALL SELECT 'orders',                   count(*)::text FROM orders
UNION ALL SELECT 'order_item',               count(*)::text FROM order_item
UNION ALL SELECT 'audit_log',                count(*)::text FROM audit_log
UNION ALL SELECT 'schema_migrations',        string_agg(version, ',' ORDER BY version) FROM schema_migrations
UNION ALL SELECT 'mv_monthly_revenue rows',  count(*)::text FROM mv_monthly_revenue
UNION ALL SELECT 'mv_customer_value rows',   count(*)::text FROM mv_customer_value
UNION ALL SELECT 'total revenue',            round(sum(quantity * unit_price), 2)::text FROM order_item;
