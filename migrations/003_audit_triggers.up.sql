BEGIN;

CREATE OR REPLACE FUNCTION fn_audit_row()
RETURNS trigger AS $$
DECLARE
    v_pk_col text := TG_ARGV[0];   -- name of the primary key column, passed by each trigger
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_log (table_name, operation, row_pk, new_data)
        VALUES (TG_TABLE_NAME, TG_OP, to_jsonb(NEW) ->> v_pk_col, to_jsonb(NEW));
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN
        -- Skip updates that did not change anything
        IF to_jsonb(OLD) IS DISTINCT FROM to_jsonb(NEW) THEN
            INSERT INTO audit_log (table_name, operation, row_pk, old_data, new_data)
            VALUES (TG_TABLE_NAME, TG_OP, to_jsonb(NEW) ->> v_pk_col,
                    to_jsonb(OLD), to_jsonb(NEW));
        END IF;
        RETURN NEW;

    ELSE  -- DELETE
        INSERT INTO audit_log (table_name, operation, row_pk, old_data)
        VALUES (TG_TABLE_NAME, TG_OP, to_jsonb(OLD) ->> v_pk_col, to_jsonb(OLD));
        RETURN OLD;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_audit_customer
    AFTER INSERT OR UPDATE OR DELETE ON customer
    FOR EACH ROW EXECUTE FUNCTION fn_audit_row('customer_id');

CREATE TRIGGER trg_audit_product
    AFTER INSERT OR UPDATE OR DELETE ON product
    FOR EACH ROW EXECUTE FUNCTION fn_audit_row('product_id');

CREATE TRIGGER trg_audit_orders
    AFTER INSERT OR UPDATE OR DELETE ON orders
    FOR EACH ROW EXECUTE FUNCTION fn_audit_row('order_id');

INSERT INTO schema_migrations (version, description)
VALUES ('003', 'audit triggers on customer, product and orders');

COMMIT;
