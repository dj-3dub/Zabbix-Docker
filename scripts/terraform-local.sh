#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage: scripts/terraform-local.sh <terraform-command> [arguments...]"
  exit 1
fi

if [[ ! -f .env ]]; then
  echo "ERROR: .env is required. Create it with: cp .env.example .env"
  exit 1
fi

set -a
# shellcheck source=/dev/null
source .env
set +a

if [[ -z "${DB_PASSWORD:-}" || "${DB_PASSWORD}" == "change-me" ]]; then
  echo "ERROR: Set a non-default DB_PASSWORD in .env before using local Terraform."
  exit 1
fi

export TF_VAR_db_user="${DB_USER:-zabbix}"
export TF_VAR_db_password="${DB_PASSWORD}"
export TF_VAR_db_name="${DB_NAME:-zabbix}"
export TF_VAR_timezone="${TZ:-UTC}"
export TF_VAR_web_port="${WEB_PORT:-8180}"
export TF_VAR_zbx_port="${ZBX_PORT:-10051}"
export TF_VAR_agent_hostname="${ZBX_AGENT_HOSTNAME:-zabbix-host}"

docker compose -f docker-compose.terraform-local.yml run --rm terraform-local "$@"
