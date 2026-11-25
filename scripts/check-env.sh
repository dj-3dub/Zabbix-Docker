#!/usr/bin/env bash
set -euo pipefail

if [[ ! -f .env ]]; then
  echo "ERROR: .env is missing. Create it with: cp .env.example .env"
  exit 1
fi

set -a
# shellcheck source=/dev/null
source .env
set +a

required=(TZ DB_USER DB_PASSWORD DB_NAME WEB_PORT ZBX_PORT ZBX_AGENT_HOSTNAME)
missing=()

for name in "${required[@]}"; do
  if [[ -z "${!name:-}" ]]; then
    missing+=("${name}")
  fi
done

if (( ${#missing[@]} > 0 )); then
  echo "ERROR: Missing required .env values: ${missing[*]}"
  exit 1
fi

if [[ "${DB_PASSWORD}" == "change-me" ]]; then
  echo "ERROR: DB_PASSWORD must be changed from the example value."
  exit 1
fi

for port in WEB_PORT ZBX_PORT; do
  if ! [[ "${!port}" =~ ^[0-9]+$ ]] || (( ${!port} < 1 || ${!port} > 65535 )); then
    echo "ERROR: ${port} must be a valid TCP port."
    exit 1
  fi
done

echo ".env preflight checks passed."
