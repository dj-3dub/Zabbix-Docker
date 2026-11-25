<p align="center">
  <img src="docs/images/zabbix_logo_500x131.png" alt="Zabbix Logo" width="220"/>
</p>

# Zabbix Monitoring Platform

A containerized observability platform built with Zabbix, PostgreSQL/TimescaleDB, and Docker Compose.

This project demonstrates monitoring, operational automation, security controls, backup and recovery procedures, and repeatable deployment practices commonly used in platform engineering and site reliability engineering environments.

---

## Overview

The platform provides a containerized monitoring solution designed to showcase operational readiness, repeatable deployments, infrastructure automation, and enterprise-style documentation.

---

## Highlights

- Multi-container architecture using Docker Compose
- PostgreSQL/TimescaleDB-backed monitoring platform
- Reproducible local deployment with Docker Compose
- Automated operational workflows using Makefiles
- Backup and restore automation
- Security-focused container configuration
- GitHub Actions validation pipeline
- Architecture documentation and operational runbooks

---

## Architecture

Docker Compose manages the monitoring application stack by default. An optional Terraform configuration can provision an AWS host and bootstrap the same Compose deployment, while local users can run the project without Terraform or AWS.

```text
Docker Compose
    │
    ▼
Monitoring Host
 ├── Zabbix Server
 ├── Zabbix Web Frontend
 ├── PostgreSQL / TimescaleDB
 └── Zabbix Agent
```

For detailed architecture diagrams and deployment flows, see:

- docs/ARCHITECTURE.md

---

## Infrastructure Provisioning

The Docker Compose deployment is self-contained and does not require Terraform, AWS credentials, or an AWS account. For an AWS-hosted deployment, the included Terraform configuration provisions the network, Ubuntu host, Docker Engine, and Zabbix stack.

The repository includes a pinned Terraform CLI container, so Terraform can be run without installing it locally:

```bash
make tf-init
make tf-plan
make tf-validate
```

The container definition is in `docker-compose.terraform.yml` and uses `hashicorp/terraform:1.17.2`. The included AWS configuration provisions a small Ubuntu Docker host and deploys this repository with Docker Compose. Review `terraform/aws/terraform.tfvars.example` before applying.

To provision AWS infrastructure:

```bash
export AWS_PROFILE=your-profile
cp terraform/aws/terraform.tfvars.example terraform/aws/terraform.tfvars
# Edit terraform/aws/terraform.tfvars, especially admin_cidr and db_password.
make tf-init
make tf-plan
make tf-apply
```

The database password is stored in SSM Parameter Store as a SecureString and read by the instance at boot through its IAM role. It is a write-only value, so it is not saved in the Terraform plan, state, or EC2 user data. The state still describes your infrastructure, so keep it private and use a remote encrypted backend outside a learning environment. `make tf-destroy` removes the AWS resources.

### Local Docker Terraform

To manage the stack locally with Terraform instead of Docker Compose:

```bash
cp .env.example .env
# Change DB_PASSWORD in .env.
make tf-local-init
make tf-local-plan
make tf-local-apply
```

This uses the Docker provider from [terraform/docker/](terraform/docker/) inside the Terraform container and mounts the local Docker socket. Open the UI at `http://localhost:8180`. Remove it with `make tf-local-destroy`.

---

## Repository Structure

```text
.
├── docs/
├── scripts/
├── terraform/
│   ├── aws/
│   └── docker/
├── backups/
├── .github/
├── docker-compose.yml
├── Makefile
└── README.md
```

---

## Quick Start

```bash
git clone https://github.com/dj-3dub/Zabbix-Docker.git
cd Zabbix-Docker
cp .env.example .env
# Change DB_PASSWORD in .env, then validate and start.
make up
```

---

## Operations

```bash
make validate
make preflight
make up
make down
make restart
make status
make logs
make diag
make backup
make restore FILE=backups/<backup-file>.sql
```

---

## Documentation

- docs/ARCHITECTURE.md
- docs/RUNBOOK.md
- docs/SECURITY.md
- docs/BACKUP_RESTORE.md

---

## Engineering Takeaways

This project provided hands-on experience across multiple disciplines commonly encountered in platform engineering, infrastructure operations, and site reliability engineering.

Key areas of learning and practical application included:

- End-to-end observability platform design and deployment
- Reproducible infrastructure deployment using Docker Compose
- Secure infrastructure practices and least-privilege design
- Containerized application deployment and lifecycle management
- Identity integration patterns and access control concepts
- Backup, recovery, and operational readiness planning
- Monitoring, diagnostics, and incident response workflows
- Technical documentation, runbook development, and architecture communication

The project reinforced the importance of treating infrastructure as a product: designing for reliability, maintainability, security, and repeatability from the beginning. These principles directly influence how I approach building, operating, and automating enterprise infrastructure environments.

---

## About

Built by **Tim Heverin**

GitHub: https://github.com/dj-3dub

LinkedIn: https://www.linkedin.com/in/tim-heverin/

---

## License

MIT License
