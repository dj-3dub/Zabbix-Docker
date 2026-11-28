<p align="center">
  <img src="docs/images/zabbix_logo_500x131.png" alt="Zabbix Logo" width="260"/>
</p>

<h1 align="center">Zabbix Monitoring Platform</h1>

<p align="center">
  <b>A production-style observability stack — Zabbix 8.0 + TimescaleDB — deployed with one command.</b><br/>
  Docker Compose locally, Terraform on AWS, with backups, diagnostics, runbooks, and CI baked in.
</p>

<p align="center">
  <a href="https://github.com/dj-3dub/Zabbix-Docker/actions/workflows/validate.yml"><img src="https://github.com/dj-3dub/Zabbix-Docker/actions/workflows/validate.yml/badge.svg" alt="Validate"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/dj-3dub/Zabbix-Docker?color=blue" alt="License: MIT"/></a>
  <a href="https://github.com/dj-3dub/Zabbix-Docker/commits/main"><img src="https://img.shields.io/github/last-commit/dj-3dub/Zabbix-Docker" alt="Last commit"/></a>
  <a href="https://github.com/dj-3dub/Zabbix-Docker/stargazers"><img src="https://img.shields.io/github/stars/dj-3dub/Zabbix-Docker?style=flat" alt="Stars"/></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Zabbix-8.0-D40000?logo=zabbix&logoColor=white" alt="Zabbix 8.0"/>
  <img src="https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 16"/>
  <img src="https://img.shields.io/badge/TimescaleDB-2.29-FDB515?logo=timescale&logoColor=black" alt="TimescaleDB 2.29"/>
  <img src="https://img.shields.io/badge/Docker_Compose-ready-2496ED?logo=docker&logoColor=white" alt="Docker Compose"/>
  <img src="https://img.shields.io/badge/Terraform-1.17-844FBA?logo=terraform&logoColor=white" alt="Terraform 1.17"/>
  <img src="https://img.shields.io/badge/AWS-EC2_%7C_SSM-FF9900?logo=amazonwebservices&logoColor=white" alt="AWS"/>
  <img src="https://img.shields.io/badge/ShellCheck-passing-4EAA25?logo=gnubash&logoColor=white" alt="ShellCheck"/>
</p>

<p align="center">
  <a href="#-quick-start">Quick Start</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-architecture">Architecture</a> •
  <a href="#-infrastructure-provisioning">Terraform</a> •
  <a href="#-operations">Operations</a> •
  <a href="#-documentation">Docs</a>
</p>

<p align="center">
  <img src="docs/screenshots/demo.gif" alt="Walkthrough of the Zabbix web UI running on this stack" width="900"/>
</p>

---

## 📖 Overview

This project packages a complete Zabbix monitoring platform into a reproducible, containerized deployment. It demonstrates monitoring, operational automation, security controls, backup and recovery procedures, and repeatable deployment practices commonly used in platform engineering and site reliability engineering environments.

## ✨ Highlights

| | Feature | Details |
|---|---|---|
| 🐳 | **One-command deploy** | `make up` runs preflight checks, validates Compose, and starts the full stack |
| 🗄️ | **Time-series storage** | PostgreSQL 16 with TimescaleDB hypertables for history and trends |
| 📌 | **Pinned versions** | Every container image and the Terraform CLI are version-pinned |
| ☁️ | **Optional AWS deploy** | Terraform provisions VPC, EC2, IAM, and SSM; secrets never land in state or user data |
| 💾 | **Backup & restore** | Scripted `pg_dump` backups and one-command restores |
| 🩺 | **Diagnostics** | `make diag` checks containers, ports, DB readiness, and logs in one pass |
| 🔒 | **Hardened containers** | `no-new-privileges`, health checks, isolated network, no default secrets |
| ✅ | **CI validation** | GitHub Actions runs Compose validation, ShellCheck, and `terraform fmt`/`validate` |
| 📚 | **Runbooks & docs** | Architecture, runbook, security, backup/restore, and upgrade guides |

---

## 🚀 Quick Start

```bash
git clone https://github.com/dj-3dub/Zabbix-Docker.git
cd Zabbix-Docker
cp .env.example .env
# Change DB_PASSWORD in .env, then validate and start.
make up
```

Open **http://localhost:8180** and sign in with the Zabbix defaults (`Admin` / `zabbix`). Change that password immediately; see [docs/SECURITY.md](docs/SECURITY.md).

> [!TIP]
> The first start takes a minute or two while the database schema is created. Run `make status` until every container reports `healthy`.

---

## 📸 Screenshots

<table>
  <tr>
    <td colspan="2" align="center"><b>Global dashboard</b><br/><img src="docs/screenshots/dashboard.png" alt="Zabbix global dashboard showing host availability, system information, and memory and CPU utilization" width="880"/></td>
  </tr>
  <tr>
    <td align="center"><b>Latest data</b><br/><img src="docs/screenshots/latest-data.png" alt="Zabbix latest data view with live item values" width="430"/></td>
    <td align="center"><b>Graphs</b><br/><img src="docs/screenshots/graphs.png" alt="Zabbix memory graphs over the last 15 minutes" width="430"/></td>
  </tr>
</table>

---

## 🏗️ Architecture

Docker Compose manages the monitoring application stack by default. An optional Terraform configuration can provision an AWS host and bootstrap the same Compose deployment, while local users can run the project without Terraform or AWS.

```mermaid
flowchart LR
    user(["👤 Browser"]) -->|"http://localhost:8180"| web

    subgraph net["Docker network: zbx-net"]
        direction LR
        web["🌐 Zabbix Web<br/>nginx + PHP"]
        server["⚙️ Zabbix Server"]
        agent["📡 Zabbix Agent 2"]
        db[("🗄️ PostgreSQL 16<br/>+ TimescaleDB")]

        web -->|SQL| db
        server -->|SQL| db
        server -->|"passive checks :10050"| agent
    end

    ext["🖥️ External agents"] -->|":10051"| server
```

The full platform design, including the optional reverse proxy, Zabbix proxy, and SSO integration:

<p align="center">
  <img src="docs/zabbix_architecture_public.png" alt="Zabbix platform architecture" width="900"/>
</p>

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for detailed diagrams and deployment flows.

---

## ☁️ Infrastructure Provisioning

The Docker Compose deployment is self-contained and does not require Terraform, AWS credentials, or an AWS account. For an AWS-hosted deployment, the included Terraform configuration provisions the network, Ubuntu host, Docker Engine, and Zabbix stack.

The repository includes a pinned Terraform CLI container, so Terraform can be run without installing it locally:

```bash
make tf-init
make tf-plan
make tf-validate
```

The container definition is in `docker-compose.terraform.yml` and uses `hashicorp/terraform:1.17.2`. The included AWS configuration provisions a small Ubuntu Docker host and deploys this repository with Docker Compose. Review `terraform/aws/terraform.tfvars.example` before applying.

<details>
<summary><b>Deploy to AWS</b></summary>

<br/>

```bash
export AWS_PROFILE=your-profile
cp terraform/aws/terraform.tfvars.example terraform/aws/terraform.tfvars
# Edit terraform/aws/terraform.tfvars, especially admin_cidr and db_password.
make tf-init
make tf-plan
make tf-apply
```

The database password is stored in SSM Parameter Store as a SecureString and read by the instance at boot through its IAM role. It is a write-only value, so it is not saved in the Terraform plan, state, or EC2 user data. The state still describes your infrastructure, so keep it private and use a remote encrypted backend outside a learning environment. `make tf-destroy` removes the AWS resources.

</details>

<details>
<summary><b>Manage the local stack with Terraform</b></summary>

<br/>

To manage the stack locally with Terraform instead of Docker Compose:

```bash
cp .env.example .env
# Change DB_PASSWORD in .env.
make tf-local-init
make tf-local-plan
make tf-local-apply
```

This uses the Docker provider from [terraform/docker/](terraform/docker/) inside the Terraform container and mounts the local Docker socket. Open the UI at `http://localhost:8180`. Remove it with `make tf-local-destroy`.

</details>

---

## 🛠️ Operations

| Command | What it does |
|---|---|
| `make validate` | Validate the Compose configuration |
| `make preflight` | Check `.env` and validate Compose |
| `make up` | Run preflight checks and start the stack |
| `make down` | Stop the stack |
| `make restart` | Restart all containers |
| `make status` | Show container status and health |
| `make logs` | Follow logs from all services |
| `make diag` | Run the full diagnostic report |
| `make backup` | Create a database backup in `backups/` |
| `make restore FILE=backups/<backup-file>.sql` | Restore the database from a backup |

Run `make help` for the full list, including Terraform and cleanup targets.

---

## 📂 Repository Structure

```text
.
├── docs/                 # Architecture, runbook, security, backup, upgrade guides
├── scripts/              # Operational scripts (backup, restore, diag, add-host, ...)
├── terraform/
│   ├── aws/              # AWS EC2 + SSM deployment
│   └── docker/           # Local Docker provider deployment
├── backups/              # Database backups (git-ignored)
├── .github/              # CI validation workflow
├── docker-compose.yml
├── Makefile
└── README.md
```

---

## 📚 Documentation

| Guide | Description |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | Components, data flow, and deployment diagrams |
| [Runbook](docs/RUNBOOK.md) | Day-to-day operations and troubleshooting |
| [Security](docs/SECURITY.md) | Hardening controls and credential handling |
| [Backup & Restore](docs/BACKUP_RESTORE.md) | Backup strategy and recovery procedures |
| [Upgrade](docs/UPGRADE.md) | Safely upgrading Zabbix and database versions |
| [Terraform](terraform/README.md) | Infrastructure provisioning details |

---

## 🧠 Engineering Takeaways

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

## 👋 About

Built by **Tim Heverin**

<p>
  <a href="https://github.com/dj-3dub"><img src="https://img.shields.io/badge/GitHub-dj--3dub-181717?logo=github" alt="GitHub"/></a>
  <a href="https://www.linkedin.com/in/tim-heverin/"><img src="https://img.shields.io/badge/LinkedIn-Tim_Heverin-0A66C2?logo=linkedin&logoColor=white" alt="LinkedIn"/></a>
</p>

---

## 📄 License

Released under the [MIT License](LICENSE).
