#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage: scripts/terraform.sh <terraform-command> [arguments...]"
  exit 1
fi

if [[ ! -d terraform ]]; then
  echo "ERROR: terraform/ does not exist. Add Terraform configuration before running Terraform."
  exit 1
fi

if ! find terraform/aws -type f -name '*.tf' -print -quit | grep -q .; then
  echo "ERROR: no Terraform .tf files were found under terraform/aws/."
  exit 1
fi

# Create ~/.aws so Docker does not create a root-owned directory for the mount.
mkdir -p "${HOME}/.aws"

docker compose -f docker-compose.terraform.yml run --rm terraform "$@"
