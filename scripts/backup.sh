#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="backups"
TIMESTAMP="$(date +%Y-%m-%d_%H%M%S)"
BACKUP_FILE="${BACKUP_DIR}/zabbix_backup_${TIMESTAMP}.sql"

if [[ -f ".env" ]]; then
  ENV_FILE=".env"
else
  echo "ERROR: .env is required for backups; refusing to use .env.example."
  echo "Create it with: cp .env.example .env"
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

mkdir -p "${BACKUP_DIR}"
# Create the dump owner-only from the first byte; it contains credentials and monitoring data.
umask 077

echo "Starting Zabbix database backup..."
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

if ! docker exec zbx-db pg_dump \
  -U "${DB_USER}" \
  -d "${DB_NAME}" \
  > "${BACKUP_FILE}"; then
  rm -f "${BACKUP_FILE}"
  echo "ERROR: pg_dump failed; partial backup removed."
  exit 1
fi

if [[ ! -s "${BACKUP_FILE}" ]]; then
  echo "ERROR: Backup file was not created or is empty."
  exit 1
fi

echo "Backup completed successfully."
echo "Location: ${BACKUP_FILE}"
echo "Size: $(du -h "${BACKUP_FILE}" | awk '{print $1}')"
