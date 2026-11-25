#!/usr/bin/env bash
set -euo pipefail

if [[ -f ".env" ]]; then
  ENV_FILE=".env"
else
  echo "ERROR: .env is required for restores; refusing to use .env.example."
  echo "Create it with: cp .env.example .env"
  exit 1
fi

if [[ $# -lt 1 ]]; then
  echo "ERROR: No backup file provided."
  echo ""
  echo "Usage:"
  echo "  make restore FILE=backups/<backup-file>.sql"
  echo ""
  echo "Available backups:"
  ls -lh backups/ 2>/dev/null || true
  exit 1
fi

BACKUP_FILE="$1"

if [[ ! -f "${BACKUP_FILE}" ]]; then
  echo "ERROR: Backup file not found: ${BACKUP_FILE}"
  exit 1
fi

if [[ ! -s "${BACKUP_FILE}" ]]; then
  echo "ERROR: Backup file is empty: ${BACKUP_FILE}"
  exit 1
fi

set -a
# shellcheck source=/dev/null
source "${ENV_FILE}"
set +a

if [[ -z "${DB_USER:-}" || -z "${DB_NAME:-}" || -z "${DB_PASSWORD:-}" || "${DB_PASSWORD}" == "change-me" ]]; then
  echo "ERROR: DB_USER, DB_NAME, and a non-default DB_PASSWORD are required in .env."
  exit 1
fi

echo "Starting Zabbix database restore..."
echo "Backup file: ${BACKUP_FILE}"

if ! docker ps --format '{{.Names}}' | grep -q '^zbx-db$'; then
  echo "ERROR: zbx-db container is not running."
  echo ""
  echo "Start the stack first:"
  echo "  make up"
  echo ""
  echo "Then verify:"
  echo "  make status"
  exit 1
fi

echo ""
echo "WARNING: This will restore data into the Zabbix database."
echo "Database: ${DB_NAME}"
echo "Container: zbx-db"
echo ""
read -r -p "Continue? [y/N] " CONFIRM

if [[ "${CONFIRM}" != "y" && "${CONFIRM}" != "Y" ]]; then
  echo "Restore cancelled."
  exit 0
fi

echo "Stopping Zabbix server and web containers..."
docker compose stop server web agent || true

psql_admin() {
  docker exec -i zbx-db psql -v ON_ERROR_STOP=1 -U "${DB_USER}" -d postgres "$@"
}

psql_target() {
  docker exec -i zbx-db psql -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" "$@"
}

echo "Dropping active database connections..."
psql_admin -v dbname="${DB_NAME}" >/dev/null <<'SQL'
SELECT pg_terminate_backend(pid) FROM pg_stat_activity
WHERE datname = :'dbname' AND pid <> pg_backend_pid();
SQL

echo "Recreating database..."
psql_admin -v dbname="${DB_NAME}" -v dbuser="${DB_USER}" <<'SQL'
DROP DATABASE IF EXISTS :"dbname";
CREATE DATABASE :"dbname" OWNER :"dbuser";
SQL

# TimescaleDB hypertables only restore cleanly in restoring mode. The setting is
# applied at database level, so it must be set in its own session before the load.
echo "Preparing TimescaleDB for restore..."
psql_target <<'SQL'
CREATE EXTENSION IF NOT EXISTS timescaledb;
SELECT timescaledb_pre_restore();
SQL

echo "Restoring backup..."
if ! psql_target --quiet < "${BACKUP_FILE}"; then
  echo ""
  echo "ERROR: Restore failed. The database is incomplete and Zabbix services were left stopped."
  echo "Fix the problem and run the restore again."
  exit 1
fi

echo "Finishing TimescaleDB restore..."
psql_target -c "SELECT timescaledb_post_restore();" >/dev/null

echo "Starting Zabbix services..."
docker compose start server web agent

echo ""
echo "Restore completed successfully."
echo "Run the following to verify:"
echo "  make status"
echo "  make logs"
