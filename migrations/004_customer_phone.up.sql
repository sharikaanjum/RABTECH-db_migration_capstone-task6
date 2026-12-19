BEGIN;

ALTER TABLE customer ADD COLUMN phone text;

ALTER TABLE customer ADD CONSTRAINT chk_customer_phone
    CHECK (phone IS NULL OR char_length(phone) >= 7);

INSERT INTO schema_migrations (version, description)
VALUES ('004', 'add optional phone column to customer');

COMMIT;
