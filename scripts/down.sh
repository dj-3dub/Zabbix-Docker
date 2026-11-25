#!/usr/bin/env bash
set -euo pipefail
# Stops the stack and keeps data volumes. Use "make clean" to delete volumes.
docker compose down
