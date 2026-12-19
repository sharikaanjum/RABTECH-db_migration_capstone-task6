BEGIN;

DROP PROCEDURE IF EXISTS place_order(integer, integer, integer, integer);

DELETE FROM schema_migrations WHERE version = '005';

COMMIT;
