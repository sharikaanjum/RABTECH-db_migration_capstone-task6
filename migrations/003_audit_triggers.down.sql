BEGIN;

DROP TRIGGER IF EXISTS trg_audit_orders   ON orders;
DROP TRIGGER IF EXISTS trg_audit_product  ON product;
DROP TRIGGER IF EXISTS trg_audit_customer ON customer;

DROP FUNCTION IF EXISTS fn_audit_row();

DELETE FROM schema_migrations WHERE version = '003';

COMMIT;
