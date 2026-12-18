CREATE TABLE IF NOT EXISTS schema_migrations (
    version      text PRIMARY KEY,
    description  text NOT NULL,
    applied_at   timestamptz NOT NULL DEFAULT now()
);

INSERT INTO schema_migrations (version, description)
VALUES ('000', 'create migration tracking table')
ON CONFLICT (version) DO NOTHING;
