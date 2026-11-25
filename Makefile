# Zabbix Monitoring Platform - Operational Helper Makefile
# Use tabs, not spaces, for command indentation.

SHELL := /bin/bash

COMPOSE := docker compose
BACKUP_DIR := backups
ARCH_DOT := docs/zabbix_architecture_public.dot
ARCH_SVG := docs/zabbix_architecture_public.svg

.PHONY: help up down restart logs status health validate pull update \
	backup restore backup-list clean diag report security arch \
	preflight tf-init tf-plan tf-apply tf-destroy tf-fmt tf-validate \
	tf-local-init tf-local-plan tf-local-apply tf-local-destroy tf-local-fmt tf-local-validate

help:
	@echo "Zabbix Monitoring Platform Commands"
	@echo ""
	@echo "Docker Operations:"
	@echo "  make up            Start the Zabbix stack"
	@echo "  make down          Stop the Zabbix stack"
	@echo "  make restart       Restart all services"
	@echo "  make logs          Follow logs for db, server, web, and agent"
	@echo "  make status        Show container status"
	@echo "  make health        Show container status and resource usage"
	@echo "  make validate      Validate docker-compose.yml"
	@echo "  make preflight     Validate .env and docker-compose.yml"
	@echo "  make pull          Pull updated images"
	@echo "  make update        Pull images and recreate containers"
	@echo ""
	@echo "Backup and Recovery:"
	@echo "  make backup        Run database backup script"
	@echo "  make restore       Restore database backup: make restore FILE=backups/file.sql"
	@echo "  make backup-list   List available backups"
	@echo ""
	@echo "Diagnostics and Security:"
	@echo "  make diag          Run Zabbix diagnostic script"
	@echo "  make report        Show operational report"
	@echo "  make security      Scan images with Trivy if installed"
	@echo "  make arch          Render architecture diagram"
	@echo ""
	@echo "Terraform (containerized):"
	@echo "  make tf-init       Initialize Terraform"
	@echo "  make tf-plan       Review Terraform execution plan"
	@echo "  make tf-apply      Apply Terraform infrastructure"
	@echo "  make tf-destroy    Destroy Terraform infrastructure"
	@echo "  make tf-fmt        Format Terraform files"
	@echo "  make tf-validate   Validate Terraform configuration"
	@echo ""
	@echo "Local Docker Terraform:"
	@echo "  make tf-local-init       Initialize local Docker Terraform"
	@echo "  make tf-local-plan       Review local Docker execution plan"
	@echo "  make tf-local-apply      Create the local Docker stack"
	@echo "  make tf-local-destroy    Remove the local Docker stack"
	@echo "  make tf-local-validate   Validate local Docker Terraform"
	@echo ""
	@echo "Cleanup:"
	@echo "  make clean         Stop stack and remove volumes"

up: preflight
	$(COMPOSE) up -d

down:
	$(COMPOSE) down

restart:
	$(COMPOSE) restart

logs:
	$(COMPOSE) logs -f db server web agent

status:
	$(COMPOSE) ps

health:
	@echo "Container status:"
	@$(COMPOSE) ps
	@echo ""
	@echo "Resource usage:"
	@docker stats --no-stream

validate:
	@$(COMPOSE) config >/dev/null
	@echo "Compose file is valid."

preflight:
	@bash scripts/check-env.sh
	@$(MAKE) validate

tf-init:
	@scripts/terraform.sh init

tf-plan:
	@scripts/terraform.sh plan

tf-apply:
	@scripts/terraform.sh apply

tf-destroy:
	@scripts/terraform.sh destroy

tf-fmt:
	@scripts/terraform.sh fmt -recursive

tf-validate:
	@scripts/terraform.sh validate

tf-local-init:
	@scripts/terraform-local.sh init

tf-local-plan:
	@scripts/terraform-local.sh plan

tf-local-apply:
	@scripts/terraform-local.sh apply

tf-local-destroy:
	@scripts/terraform-local.sh destroy

tf-local-fmt:
	@scripts/terraform-local.sh fmt -recursive

tf-local-validate:
	@scripts/terraform-local.sh validate

pull:
	$(COMPOSE) pull

update: preflight pull
	$(COMPOSE) up -d
	$(COMPOSE) ps

backup:
	@mkdir -p $(BACKUP_DIR)
	@if [[ -x scripts/backup.sh ]]; then \
		bash scripts/backup.sh; \
	else \
		echo "scripts/backup.sh not found or not executable."; \
		exit 1; \
	fi

restore:
	@if [[ -z "$(FILE)" ]]; then \
		echo "Usage: make restore FILE=backups/<backup-file>.sql"; \
		exit 1; \
	fi
	@if [[ -x scripts/restore.sh ]]; then \
		bash scripts/restore.sh "$(FILE)"; \
	else \
		echo "scripts/restore.sh not found or not executable."; \
		exit 1; \
	fi

backup-list:
	@mkdir -p $(BACKUP_DIR)
	@ls -lh $(BACKUP_DIR) || true

diag:
	@if [[ -x scripts/zbxdiag.sh ]]; then \
		bash scripts/zbxdiag.sh; \
	else \
		echo "scripts/zbxdiag.sh not found or not executable."; \
		exit 1; \
	fi

report:
	@echo "=== Docker Compose Status ==="
	@$(COMPOSE) ps
	@echo ""
	@echo "=== Docker Networks ==="
	@docker network ls
	@echo ""
	@echo "=== Docker Volumes ==="
	@docker volume ls
	@echo ""
	@echo "=== Resource Usage ==="
	@docker stats --no-stream

security:
	@if command -v trivy >/dev/null 2>&1; then \
		for image in $$($(COMPOSE) config --images | sort -u); do \
			trivy image "$$image"; \
		done; \
	else \
		echo "Trivy is not installed."; \
		echo "Install with: sudo apt install trivy -y"; \
	fi

arch:
	@if command -v dot >/dev/null 2>&1; then \
		if [[ -f "$(ARCH_DOT)" ]]; then \
			dot -Tsvg "$(ARCH_DOT)" -o "$(ARCH_SVG)"; \
			echo "Architecture diagram rendered to $(ARCH_SVG)"; \
		else \
			echo "$(ARCH_DOT) not found."; \
			exit 1; \
		fi \
	else \
		echo "Graphviz is not installed."; \
		echo "Install with: sudo apt install graphviz -y"; \
	fi

clean:
	@echo "WARNING: This will stop the stack and remove volumes."
	@read -p "Continue? [y/N] " confirm; \
	if [[ "$$confirm" == "y" || "$$confirm" == "Y" ]]; then \
		$(COMPOSE) down -v; \
	else \
		echo "Aborted."; \
	fi
