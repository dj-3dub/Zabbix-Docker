# Changelog

## Unreleased

### Changed

- Upgraded PostgreSQL from 16 to 18 (`timescale/timescaledb:2.29.3-pg18`). Existing installations must move their data with a backup and restore; see the "PostgreSQL 16 to 18" section of [docs/UPGRADE.md](docs/UPGRADE.md).
- Refreshed the README with badges, screenshots, a demo GIF, and architecture diagrams.

## 1.0.0 - 2026-06-04

### Added

- Docker Compose deployment for Zabbix Server, Zabbix Web, Zabbix Agent 2, and PostgreSQL/TimescaleDB
- Version-pinned container images
- Persistent Docker volumes for database and Zabbix data
- Makefile-based operational commands
- Backup and restore automation
- Diagnostic script for stack validation and troubleshooting
- Security-focused container configuration
- GitHub Actions validation workflow
- Architecture documentation and diagrams
- Operations runbook
- Security guide
- Backup and restore guide
- Upgrade guide
