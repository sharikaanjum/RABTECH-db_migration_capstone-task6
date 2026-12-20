<#
 backup.ps1
 Timestamped pg_dump backup with verification, logging and retention.

 The database password is NOT stored in this script. pg_dump reads it
 from the pgpass.conf file in %APPDATA%\postgresql (see README).

 Usage:
   powershell -NoProfile -ExecutionPolicy Bypass -File backup.ps1
   powershell -NoProfile -ExecutionPolicy Bypass -File backup.ps1 -RetentionDays 14

 Exit code: 0 on success, 1 on failure.
#>
param(
    [string]$PgBin         = "C:\Program Files\PostgreSQL\19\bin",
    [string]$Database      = "internship_db_task6",
    [string]$DbHost        = "localhost",
    [int]   $Port          = 5432,
    [string]$DbUser        = "postgres",
    [string]$BackupDir     = "C:\db-backups",
    [int]   $RetentionDays = 7
)

$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force $BackupDir | Out-Null

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$file  = Join-Path $BackupDir "${Database}_${stamp}.dump"
$log   = Join-Path $BackupDir "backup.log"

function Write-Log([string]$message) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $message" | Add-Content -Path $log
}

try {
    Write-Log "START backup of $Database"

    # 1. Take the backup (custom format: compressed, restorable with pg_restore)
    & "$PgBin\pg_dump.exe" -h $DbHost -p $Port -U $DbUser -Fc -f $file $Database
    if ($LASTEXITCODE -ne 0) { throw "pg_dump failed with exit code $LASTEXITCODE" }

    # 2. Verify: the archive must be readable and must list its contents
    $entries = & "$PgBin\pg_restore.exe" --list $file
    if ($LASTEXITCODE -ne 0 -or -not $entries) { throw "backup verification failed" }

    $sizeMb = [math]::Round((Get-Item $file).Length / 1MB, 2)
    Write-Log "OK    $file ($sizeMb MB)"

    # 3. Retention: delete this database's backups older than RetentionDays
    Get-ChildItem -Path $BackupDir -Filter "${Database}_*.dump" |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$RetentionDays) } |
        ForEach-Object {
            Remove-Item $_.FullName -Force
            Write-Log "PRUNE deleted old backup $($_.Name)"
        }
}
catch {
    Write-Log "FAILED $_"
    # Do not keep a broken or partial backup file
    if (Test-Path $file) { Remove-Item $file -Force }
    exit 1
}
