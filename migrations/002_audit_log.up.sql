BEGIN;

CREATE TABLE audit_log (
    audit_id    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name  text NOT NULL,
    operation   text NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    row_pk      text NOT NULL,
    old_data    jsonb,
    new_data    jsonb,
    changed_by  text NOT NULL DEFAULT current_user,
    changed_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_table_time ON audit_log (table_name, changed_at);

INSERT INTO schema_migrations (version, description)
VALUES ('002', 'create audit log table');

COMMIT;
