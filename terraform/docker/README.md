# Local Docker Terraform configuration

This configuration manages the Zabbix stack directly through the Docker provider. It is separate from `terraform/aws/`, which provisions an AWS host.

The wrapper script reads `.env` and passes the database and port settings to Terraform:

```bash
make tf-local-init
make tf-local-plan
make tf-local-apply
```

The Terraform container mounts `/var/run/docker.sock`, so it needs access to the local Docker daemon. This is equivalent to granting the container control over Docker and should only be used with trusted configuration.

Remove the local stack with:

```bash
make tf-local-destroy
```
