
BEGIN;

-- Drop children first, because a table can't be dropped while another one points at it
DROP TABLE IF EXISTS order_item;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS product;
DROP TABLE IF EXISTS customer;

DELETE FROM schema_migrations WHERE version = '001';

COMMIT;
