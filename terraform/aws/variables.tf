variable "aws_region" {
  description = "AWS region in which to deploy the monitoring host."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name used for AWS resource names and tags."
  type        = string
  default     = "zabbix-monitoring"
}

variable "instance_type" {
  description = "EC2 instance type for the Docker host."
  type        = string
  default     = "t3.small"
}

variable "ssh_key_name" {
  description = "Existing EC2 key pair name. Leave null to disable SSH access."
  type        = string
  default     = null
}

variable "admin_cidr" {
  description = "CIDR allowed to access SSH and the Zabbix web UI, for example \"203.0.113.10/32\". Required: there is no open default."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0))
    error_message = "admin_cidr must be a valid IPv4 CIDR block, such as 203.0.113.10/32."
  }

  validation {
    condition     = var.admin_cidr != "0.0.0.0/0" || var.allow_public_access
    error_message = "admin_cidr is 0.0.0.0/0, which exposes the HTTP web UI to the internet. Restrict it, or set allow_public_access = true."
  }
}

variable "zabbix_server_cidr" {
  description = "CIDR allowed to reach the Zabbix server port (10051) for active agents and senders. Required: there is no open default."
  type        = string

  validation {
    condition     = can(cidrhost(var.zabbix_server_cidr, 0))
    error_message = "zabbix_server_cidr must be a valid IPv4 CIDR block."
  }

  validation {
    condition     = var.zabbix_server_cidr != "0.0.0.0/0" || var.allow_public_access
    error_message = "zabbix_server_cidr is 0.0.0.0/0. Restrict it, or set allow_public_access = true."
  }
}

variable "allow_public_access" {
  description = "Explicitly allow 0.0.0.0/0 for admin_cidr or zabbix_server_cidr. Leave false outside short-lived labs."
  type        = bool
  default     = false
}

variable "repository_url" {
  description = "Git repository URL cloned onto the EC2 host."
  type        = string
  default     = "https://github.com/dj-3dub/Zabbix-Docker.git"
}

variable "repository_ref" {
  description = "Git branch, tag, or commit checked out on the EC2 host."
  type        = string
  default     = "main"
}

variable "ubuntu_ami_id" {
  description = "Optional Ubuntu 24.04 AMI override for the selected region."
  type        = string
  default     = null
}

variable "db_password" {
  description = "Zabbix database password, written to SSM Parameter Store. Ephemeral: it is never saved in the plan or state, so supply it on every plan and apply (tfvars file or TF_VAR_db_password)."
  type        = string
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = length(var.db_password) >= 12
    error_message = "db_password must be at least 12 characters."
  }

  validation {
    condition     = !strcontains(var.db_password, "'") && !strcontains(var.db_password, "\n")
    error_message = "db_password must not contain single quotes or newlines (it is written single-quoted into .env)."
  }
}

variable "db_password_version" {
  description = "Increase this to write a new db_password to SSM. Terraform cannot see write-only values, so changing db_password alone does nothing."
  type        = number
  default     = 1
}

variable "aws_cli_image" {
  description = "AWS CLI container image the host uses at boot to read the password from SSM."
  type        = string
  default     = "amazon/aws-cli:2.32.0"
}
