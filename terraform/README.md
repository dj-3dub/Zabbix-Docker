# Terraform configuration

Two independent configurations live here. Both run through a pinned Terraform container, so Terraform does not need to be installed on the host.

| Folder | What it manages | Make targets |
| --- | --- | --- |
| `aws/` | A VPC, public subnet, security group, and Ubuntu EC2 host that clones this repository and starts the Compose stack | `make tf-init`, `tf-plan`, `tf-apply`, `tf-destroy` |
| `docker/` | The Zabbix containers on your local Docker engine, through the Docker provider | `make tf-local-init`, `tf-local-plan`, `tf-local-apply`, `tf-local-destroy` |

## AWS

1. Copy `aws/terraform.tfvars.example` to `aws/terraform.tfvars` and set `admin_cidr`, `zabbix_server_cidr` and `db_password`. The CIDRs have no default; `0.0.0.0/0` is rejected unless you also set `allow_public_access = true`.
2. Make AWS credentials available. The container mounts `~/.aws` read-only and passes through `AWS_PROFILE`, `AWS_REGION`, `AWS_DEFAULT_REGION`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` and `TF_VAR_db_password` when they are set on the host.
3. Run `make tf-init`, `make tf-plan`, then `make tf-apply`.

### Database password

`db_password` is written to the SSM SecureString `/<project_name>/db-password`, encrypted with the AWS managed `aws/ssm` key. It is never stored in EC2 user data, the Terraform plan, or the state: the variable is ephemeral and the parameter uses the write-only `value_wo` argument (this needs Terraform 1.11 or later; the container uses 1.17.2).

At boot the instance reads the parameter through an IAM role that can only `ssm:GetParameter` that one parameter, then writes `/opt/<project_name>/.env` with mode 600. IMDSv2 is required with a hop limit of 1, so containers on the default bridge network cannot use the role.

Because Terraform cannot see write-only values:

- Supply `db_password` on every plan and apply, not only the first one.
- Changing `db_password` alone does nothing. Also increase `db_password_version` to write the new value to SSM.
- Updating the SSM value does not change the running database. A new password only applies to a new host, or after you change it in PostgreSQL and in `.env` on the host yourself.

The password must be at least 12 characters and must not contain single quotes or newlines.

Keep the state private anyway, since it describes your infrastructure, and use an encrypted remote backend outside a lab.

The web UI is served over plain HTTP on port 8180. Put it behind a TLS reverse proxy or a VPN before exposing it beyond a trusted network.

Changing `user_data` does not replace the instance (the root volume holds the monitoring data and is deleted with the instance), so bootstrap changes only apply to new hosts.

## Local Docker

`make tf-local-*` reads `.env`, mounts the Docker socket into the Terraform container, and creates containers named `zabbix-local-*`. They bind the same host ports as the Compose stack, so run one or the other, not both. See `docker/README.md`.
