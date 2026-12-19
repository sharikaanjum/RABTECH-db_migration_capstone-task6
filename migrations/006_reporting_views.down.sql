BEGIN;

DROP MATERIALIZED VIEW IF EXISTS mv_customer_value;
DROP MATERIALIZED VIEW IF EXISTS mv_monthly_revenue;

DELETE FROM schema_migrations WHERE version = '006';

COMMIT;
