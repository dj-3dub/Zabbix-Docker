# Upgrade Guide

## Purpose

This document describes the recommended process for upgrading the Zabbix Docker Monitoring Stack.

The goal is to minimize downtime, protect monitoring data, preserve observability, and provide a repeatable upgrade workflow for Zabbix, PostgreSQL/TimescaleDB, Docker images, and supporting components.

---

# Upgrade Philosophy

All upgrades should follow a controlled process:

- Backup first
- Validate compatibility
- Review release notes
- Upgrade in small increments
- Verify functionality
- Maintain rollback capability

This stack currently upgrades from Zabbix 7.4 to the 8.0 major release. Treat this as a schema-changing upgrade: take and verify a database backup, review the Zabbix 8.0 release notes, and schedule a maintenance window before deploying.

The monitoring platform is a critical operational service. Upgrades should be approached with the same discipline applied to production infrastructure.

---

# Components Covered

| Component | Upgrade Method |
|------------|------------|
| Zabbix Server | Docker image update |
| Zabbix Web Frontend | Docker image update |
| Zabbix Agent 2 | Docker image update |
| PostgreSQL / TimescaleDB | Controlled image upgrade |
| Docker Compose | Host package update |
| Docker Engine | Host package update |

---

# Pre-Upgrade Checklist

Complete the following before every upgrade:

[ ] Review vendor release notes

[ ] Create a database backup

[ ] Verify backup integrity

[ ] Document current versions

[ ] Verify available disk space

[ ] Confirm maintenance window

[ ] Verify rollback procedure

[ ] Notify stakeholders (if applicable)

---

# Document Current Versions

Check running containers:

```bash
docker compose ps
```

Review image versions:

```bash
docker compose images
```

Example:

```text
zabbix/zabbix-server-pgsql      alpine-8.0.0
zabbix/zabbix-web-nginx-pgsql  alpine-8.0.0
zabbix/zabbix-agent2           alpine-8.0.0
timescale/timescaledb          2.29.3-pg18
```

---

# Create Backup

Always create a backup before upgrading.

```bash
make backup
```

Verify backup:

```bash
ls -lh backups/
```

Confirm backup size is reasonable and file creation completed successfully.

---

# Review Release Notes

Before updating image versions:

- Review Zabbix release notes
- Review PostgreSQL release notes
- Review TimescaleDB release notes
- Identify schema or compatibility changes
- Review deprecated functionality

Recommended sources:

- Zabbix Documentation
- PostgreSQL Documentation
- TimescaleDB Documentation
- Docker Hub release pages

---

# Pull Updated Images

Update image versions in:

```text
docker-compose.yml
```

Example:

```yaml
image: zabbix/zabbix-server-pgsql:alpine-8.0.0
```

Pull new images:

```bash
docker compose pull
```

Verify:

```bash
docker compose images
```

---

# Perform Upgrade

Deploy updated containers:

```bash
docker compose up -d
```

Verify service startup:

```bash
docker compose ps
```

Expected:

```text
db        running
server    running
web       running
agent     running
```

---

# Post-Upgrade Validation

Run diagnostics:

```bash
make diag
```

Review logs:

```bash
make logs
```

Verify:

- Containers are healthy
- Web UI loads successfully
- Dashboard renders correctly
- Agents are reporting
- Historical metrics remain available
- Triggers function correctly
- Alerts are generated normally

---

# Upgrade Validation Checklist

[ ] Database healthy

[ ] Server healthy

[ ] Web frontend healthy

[ ] Agent connected

[ ] Dashboard accessible

[ ] Historical data visible

[ ] Triggers functioning

[ ] Backup procedures verified

---

# Rollback Procedure

If issues are encountered:

## Stop Services

```bash
make down
```

## Revert Image Versions

Update image tags in:

```text
docker-compose.yml
```

Return to the previous known-good versions.

## Restart Services

```bash
make up
```

Verify:

```bash
make status
```

---

# Database Recovery

If database corruption or migration issues occur:

Restore the most recent backup:

```bash
make restore FILE=backups/<backup-file>.sql
```

Verify:

```bash
make diag
```

---

# Major Version Upgrades

Major upgrades require additional planning.

Examples:

```text
Zabbix 7.2 → 7.4
PostgreSQL 16 → PostgreSQL 18
TimescaleDB major version changes
```

Before proceeding:

- Validate compatibility
- Review migration documentation
- Test in a lab environment
- Verify backup and restore procedures

Major upgrades should always be tested before deployment.

## Zabbix 7.4 to 8.0 with TimescaleDB 2.29

This release moves Zabbix from 7.4 to 8.0, moves TimescaleDB from 2.17 to 2.29, and turns on TimescaleDB in Zabbix (`ENABLE_TIMESCALEDB=true` on the server). Earlier versions of this stack ran on the TimescaleDB image without enabling the extension, so history tables were ordinary PostgreSQL tables.

TimescaleDB is pinned to 2.29.x because Zabbix 8.0.0 refuses to start on newer releases (`Unsupported DB! ... Recommended version is up to TimescaleDB Community Edition 2.29.x`). Do not raise the TimescaleDB image past the range the Zabbix release notes support: a TimescaleDB extension cannot be downgraded once a database has been updated to a newer version.

On first start after the upgrade, the server:

1. Upgrades the Zabbix database schema to 8.0.
2. Creates the `timescaledb` extension and converts the history and trends tables to hypertables. On a large existing database this can take a long time; the server healthcheck allows 180 seconds before it starts counting failures, so expect it to report `unhealthy` until the conversion finishes.

If an older database already had the extension created at 2.17, update it after the new image starts:

```bash
docker exec -it zbx-db psql -U zabbix -d zabbix -X -c "ALTER EXTENSION timescaledb UPDATE;"
```

Take a backup with `make backup` first, and check `docker compose logs server` for TimescaleDB version warnings.

## PostgreSQL 16 to 18

The database image moved from `timescale/timescaledb:2.29.3-pg16` to `timescale/timescaledb:2.29.3-pg18`. Zabbix 8.0 supports PostgreSQL 15 through 18, and the TimescaleDB version stays at 2.29.3.

A PostgreSQL major upgrade cannot reuse the old data directory. If you only change the image tag, the database container fails to start against the existing `zbx-db-data` volume. Existing installations move their data with a dump and restore. New installations need no extra steps.

1. With the stack still running on PostgreSQL 16, take and check a backup:

   ```bash
   make backup
   ls -lh backups/
   ```

2. Stop the stack and keep a copy of the PostgreSQL 16 volume for rollback:

   ```bash
   make down
   docker volume create zbx-db-data-pg16-safety
   docker run --rm \
     -v zabbix-monitoring_zbx-db-data:/from:ro \
     -v zbx-db-data-pg16-safety:/to \
     alpine:3.20 sh -c 'cp -a /from/. /to/'
   ```

3. Remove the old database volume and start on PostgreSQL 18. Zabbix creates an empty schema on first start; the restore replaces it.

   ```bash
   docker volume rm zabbix-monitoring_zbx-db-data
   make up
   make status   # wait until every container is healthy
   ```

4. Restore the backup:

   ```bash
   make restore FILE=backups/<backup-file>.sql
   ```

5. Verify the new version and the data:

   ```bash
   docker exec zbx-db psql -U zabbix -d zabbix -tAc "SELECT version();"
   docker exec zbx-db psql -U zabbix -d zabbix -tAc "SELECT count(*) FROM timescaledb_information.hypertables;"
   make diag
   ```

   The first query should report PostgreSQL 18, and the second should return 10. Check that hosts, items, and history in the web UI match what you had before.

`pg_dump` warns about circular foreign keys on `continuous_agg` during the backup. That warning comes from TimescaleDB's internal catalog, and the restore script handles it by running `timescaledb_pre_restore()` and `timescaledb_post_restore()` around the load.

### Rolling back to PostgreSQL 16

PostgreSQL 16 cannot read a PostgreSQL 18 data directory, so reverting only the image tag does not work. To roll back, stop the stack, set the image back to `2.29.3-pg16` in `docker-compose.yml`, replace the contents of the database volume with the safety copy, and start the stack:

```bash
make down
docker run --rm \
  -v zbx-db-data-pg16-safety:/from:ro \
  -v zabbix-monitoring_zbx-db-data:/to \
  alpine:3.20 sh -c 'find /to -mindepth 1 -delete && cp -a /from/. /to/'
make up
```

Remove the safety volume with `docker volume rm zbx-db-data-pg16-safety` once you are confident in the upgrade.

---

# Security Update Process

Monthly:

- Review Zabbix releases
- Review PostgreSQL releases
- Review TimescaleDB releases
- Review Docker image updates

Quarterly:

- Review security advisories
- Audit image versions
- Validate container hardening configuration

---

# Failed Upgrade Recovery

If services fail after an upgrade:

Check service status:

```bash
make status
```

Review logs:

```bash
make logs
```

Run diagnostics:

```bash
make diag
```

Rollback if necessary.

Restore backups if recovery cannot be achieved through rollback.

---

# Maintenance Schedule

| Task | Frequency |
|--------|--------|
| Backup Verification | Monthly |
| Image Review | Monthly |
| Dependency Review | Quarterly |
| Restore Testing | Quarterly |
| Full Upgrade Exercise | Annually |

---

# Recommended Upgrade Workflow

```bash
make backup
docker compose pull
docker compose up -d
make diag
make logs
```

If successful:

```text
Upgrade completed successfully.
```

If unsuccessful:

```text
Rollback to previous versions.
Restore backup if necessary.
```

---

# References

Official Documentation:

- Zabbix Documentation
- PostgreSQL Documentation
- TimescaleDB Documentation
- Docker Documentation

---

# Summary

The safest upgrade strategy is:

1. Backup first.
2. Upgrade in small increments.
3. Validate functionality.
4. Maintain rollback capability.
5. Test recovery procedures regularly.

Following this process helps ensure monitoring continuity while reducing upgrade-related risk.
