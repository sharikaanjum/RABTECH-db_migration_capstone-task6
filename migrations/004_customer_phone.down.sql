BEGIN;

ALTER TABLE customer DROP CONSTRAINT IF EXISTS chk_customer_phone;
ALTER TABLE customer DROP COLUMN IF EXISTS phone;

DELETE FROM schema_migrations WHERE version = '004';

COMMIT;
