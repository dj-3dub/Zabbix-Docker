#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

# Safety: ensure we're in the zabbix project
test -f docker-compose.yml || { echo "docker-compose.yml not found"; exit 1; }

if [[ -f .env ]]; then
  set -a
  # shellcheck source=/dev/null
  source .env
  set +a
fi

echo "==> Redeploying stack..."

# Restart only agent first (fast path); if not running yet, bring all up
if docker compose ps --services --status running | grep -q '^agent$'; then
  docker compose up -d --force-recreate agent
else
  docker compose up -d
fi

echo "==> Current status:"
docker compose ps

echo
echo "==> Recent agent logs:"
docker logs --tail=100 zbx-agent || true

echo
echo "Done. Open the UI at: http://$(hostname -I | awk '{print $1}'):${WEB_PORT:-8180}"
echo "If this is a fresh install, sign in as Admin / zabbix and change the password immediately."
