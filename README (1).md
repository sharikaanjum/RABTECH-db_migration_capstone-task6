# Production Database Migration & Backup Strategy

RabTech Academy SQL internship, capstone project. A PostgreSQL database managed the way a production system is: version-controlled migrations with rollbacks, automatic audit logging, a stored procedure for placing orders, materialized views for reporting, and a tested backup and disaster recovery plan.

Tested on PostgreSQL 19 and Windows PowerShell.

## Repository structure

| Path | Contents |
|---|---|
| `migrations/` | Numbered `.up.sql` and `.down.sql` scripts, one pair per schema change |
| `seed/seed_data.sql` | Repeatable sample data: 2,000 customers, 20 products, 60,000 orders, 120,000 order lines |
| `backup/backup.ps1` | Automated backup script: timestamped, verified, logged, with retention |
| `backup/verify_counts.sql` | Row counts and a revenue fingerprint, used to prove a restore is identical |

## 1. Migrations

Every schema change is a pair of scripts. The **up** script applies the change and the **down** script undoes exactly that change. Each script runs inside one transaction (`BEGIN ... COMMIT`), so it is applied completely or not at all. A table, `schema_migrations`, records which versions are applied: every up script adds a row and every down script removes it.

| Version | Description |
|---|---|
| 000 | `schema_migrations` tracking table |
| 001 | Core tables: `customer`, `product`, `orders`, `order_item` |
| 002 | `audit_log` table |
| 003 | Audit trigger function and triggers on `customer`, `product`, `orders` |
| 004 | Optional `phone` column on `customer`, with a CHECK constraint |
| 005 | `place_order` stored procedure |
| 006 | Materialized views `mv_monthly_revenue` and `mv_customer_value` |

**Rules**

- Apply up scripts in ascending order and down scripts in **descending** order. Undo `003` before `002`, because the trigger function writes into `audit_log`. The `002` down script checks this and stops with a clear message if triggers still exist.
- A down script that drops a column destroys its data. Take a backup before running migrations in production.
- Check the current state at any time:

```sql
SELECT version, description, applied_at FROM schema_migrations ORDER BY version;
```

**Apply all migrations to an empty database** (from the repository folder; the password comes from `pgpass.conf`, see section 4):

```powershell
$PG = "C:\Program Files\PostgreSQL\19\bin"
& "$PG\createdb.exe" -h localhost -U postgres mydb
Get-ChildItem migrations -Filter *.up.sql | Sort-Object Name | ForEach-Object {
    & "$PG\psql.exe" -h localhost -U postgres -d mydb -v ON_ERROR_STOP=1 -f $_.FullName
}
```

**Undo the latest migration**, for example `006`:

```powershell
& "$PG\psql.exe" -h localhost -U postgres -d mydb -v ON_ERROR_STOP=1 -f migrations\006_reporting_views.down.sql
```

## 2. Audit logging

`fn_audit_row()` is a trigger function that runs after every INSERT, UPDATE and DELETE on `customer`, `product` and `orders`. It writes one row to `audit_log` with the table, the operation, the primary key, the old and new row as JSON, the database user and the time. Updates that change nothing are skipped.

Because the row is stored as JSON, the trigger keeps working when columns are added (migration `004` needed no trigger change).

```sql
SELECT changed_at, changed_by, operation, old_data ->> 'city' AS old_city, new_data ->> 'city' AS new_city
FROM audit_log WHERE table_name = 'customer' ORDER BY audit_id DESC;
```

## 3. Stored procedure and materialized views

**`place_order(customer_id, product_id, quantity, INOUT order_id)`** locks the product row with `FOR UPDATE`, checks the stock, creates the order and its line (copying the current unit price) and reduces the stock. It runs as one transaction, so a failed call changes nothing. It rejects a zero quantity, an unknown product, insufficient stock and an unknown customer. Its changes are logged by the audit triggers automatically.

```sql
DO $$
DECLARE v_order integer;
BEGIN
    CALL place_order(1, 1, 2, v_order);
    RAISE NOTICE 'Order % placed', v_order;
END $$;
```

**Materialized views** store the result of a reporting query so dashboards can read it instantly. They go stale until refreshed. Each has a unique index so it can be refreshed without blocking readers:

```sql
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_monthly_revenue;
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_customer_value;
```

After loading `seed/seed_data.sql` into a database that already has migration `006`, run the two refresh commands above, otherwise the views still show the empty tables.

## 4. Backup strategy

| Item | Choice |
|---|---|
| Tool | `pg_dump` in custom format (`-Fc`): compressed, and restorable with `pg_restore` (a plain `.sql` dump is also supported with `-Fp`) |
| Script | `backup/backup.ps1` |
| Schedule | Daily at 21:00 through Windows Task Scheduler (task `task6-db-backup`), with `StartWhenAvailable` so a missed run happens when the computer is next on |
| File names | `<database>_<yyyyMMdd_HHmmss>.dump` |
| Verification | After each backup the script runs `pg_restore --list` on the file. A backup that cannot be read is deleted and the run is logged as FAILED. |
| Logging | `backup.log` in the backup folder: START, OK with the file size, PRUNE and FAILED lines |
| Retention | Backups older than 7 days are deleted (`-RetentionDays` changes this) |
| Password | **Not stored in the script or the repository.** `pg_dump` reads it from `%APPDATA%\postgresql\pgpass.conf`, a local file with the line `localhost:5432:*:postgres:<password>`. |

Run it by hand:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File backup\backup.ps1
```

Register the schedule:

```powershell
$action   = New-ScheduledTaskAction -Execute "powershell.exe" -Argument '-NoProfile -ExecutionPolicy Bypass -File "C:\db-backups\backup.ps1"'
$trigger  = New-ScheduledTaskTrigger -Daily -At "9:00PM"
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName "task6-db-backup" -Action $action -Trigger $trigger -Settings $settings
```

## 5. Disaster recovery runbook

Use this when data has been deleted or corrupted, or the database is lost.

1. **Stop writes.** Stop the applications that use the database, so nothing new is written while you recover.
2. **Choose the backup.** Pick the newest `.dump` file in the backup folder from before the problem. Check `backup.log` for `OK` lines and file sizes.
3. **Restore into a new database first** if you are unsure, and compare it with the damaged one before replacing anything.
4. **Restore.** To replace the damaged database:

```powershell
$PG = "C:\Program Files\PostgreSQL\19\bin"
$dump = "C:\db-backups\internship_db_task6_20261220_194812.dump"   # the file you chose
& "$PG\dropdb.exe"    -h localhost -U postgres --force --if-exists internship_db_task6
& "$PG\createdb.exe"  -h localhost -U postgres internship_db_task6
& "$PG\pg_restore.exe" -h localhost -U postgres -d internship_db_task6 --no-owner $dump
```

`--force` disconnects every open session. Replace the database name if you restore into a different one.

5. **Verify.** Run `backup/verify_counts.sql` on the restored database and compare it with the figures you recorded. Then check that the logic came back: insert a test customer, confirm a row appears in `audit_log`, and delete the test customer. Confirm that `fn_audit_row` and `place_order` exist.
6. **Restart the applications** and record the incident: what happened, which backup was used, and how much data was lost.

## 6. Disaster drill results

A drill was run on a copy of the database (`internship_db_restore_test`), treated as production.

| Moment | Orders | Order lines | Revenue |
|---|---|---|---|
| Before the accident | 60,001 | 120,001 | 893,769,050.00 |
| After an accidental `DELETE FROM orders WHERE order_date < '2026-07-01'` | 28,742 | 57,483 | 429,444,750.00 |
| Lost | 31,259 | 62,518 | 464,324,300.00 |
| After restoring the backup | 60,001 | 120,001 | **893,769,050.00** |

- The restored revenue matches the original exactly, and every table count and the migration list (`000` to `006`) matched.
- The audit trigger and the stored procedure worked in the restored database, and both materialized views were restored with their data.
- The audit log recorded all 31,259 deleted orders with their old values.
- **Recovery time (RTO): 1.76 seconds** to drop, recreate and restore the database. This applies to a database of about 0.76 MB compressed. Recovery time grows with database size, so it must be measured again for a larger database.
- **Recovery point (RPO):** with a daily backup, up to 24 hours of changes can be lost. A restore returns the database to the moment of the backup.

## 7. Backup tests

| Test | Result |
|---|---|
| Backup contents | `pg_restore --list` showed tables, `fn_audit_row`, `place_order`, the triggers, the materialized views and their data |
| Retention | In a test folder, a backup aged by 10 days was deleted by the next run, and the log recorded a `PRUNE` line |
| Scheduled run | A run started from Task Scheduler produced a new dated `.dump` file and fresh `START` and `OK` log lines |

## 8. Limits and lessons

- **A restore is only proven by restoring.** The first backup taken during development did not contain the materialized views, because migration `006` was not applied at that moment. Checking the contents of a backup, not just its size, caught it.
- **Verify a scheduled backup by its log and its new file, not by the task result code.** The first test run reported result `0` while the task was still queued, because Windows refuses to start a task on battery power by default.
- **Backups and database share one computer.** A disk failure would lose both. A real plan copies backups to another disk or to cloud storage.
- **Scheduled backups need the computer to be on** and the user to be signed in.
- **`pg_dump` is a logical backup.** It restores to the moment it was taken. Point-in-time recovery (restoring to a chosen minute) needs WAL archiving with `pg_basebackup`, which is not implemented here.
- **Down migrations run in reverse order**, and dropping a column loses its data.

## Rebuild from the repository

```powershell
$PG = "C:\Program Files\PostgreSQL\19\bin"
& "$PG\createdb.exe" -h localhost -U postgres mydb
Get-ChildItem migrations -Filter *.up.sql | Sort-Object Name | ForEach-Object {
    & "$PG\psql.exe" -h localhost -U postgres -d mydb -v ON_ERROR_STOP=1 -f $_.FullName
}
& "$PG\psql.exe" -h localhost -U postgres -d mydb -v ON_ERROR_STOP=1 -f seed\seed_data.sql
& "$PG\psql.exe" -h localhost -U postgres -d mydb -c "REFRESH MATERIALIZED VIEW mv_monthly_revenue; REFRESH MATERIALIZED VIEW mv_customer_value;"
& "$PG\psql.exe" -h localhost -U postgres -d mydb -f backup\verify_counts.sql
```

Expected after seeding: customer 2000, product 20, orders 60000, order_item 120000, audit_log 0, schema_migrations `000,001,002,003,004,005,006`, 12 rows in `mv_monthly_revenue` and 2000 in `mv_customer_value`.
