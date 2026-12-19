BEGIN;

-- Safeguard: refuse to drop the audit table while its triggers still exist
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_trigger WHERE tgname LIKE 'trg_audit_%') THEN
        RAISE EXCEPTION 'Run 003_audit_triggers.down.sql before undoing 002';
    END IF;
END
$$;

DROP TABLE IF EXISTS audit_log;

DELETE FROM schema_migrations WHERE version = '002';

COMMIT;
