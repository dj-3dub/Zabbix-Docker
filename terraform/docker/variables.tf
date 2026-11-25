variable "project_name" {
  description = "Prefix used for local Docker resources."
  type        = string
  default     = "zabbix-local"
}

variable "db_user" {
  description = "PostgreSQL user."
  type        = string
  default     = "zabbix"
}

variable "db_password" {
  description = "PostgreSQL password, supplied from .env by the wrapper script."
  type        = string
  sensitive   = true
}

variable "db_name" {
  description = "PostgreSQL database name."
  type        = string
  default     = "zabbix"
}

variable "timezone" {
  description = "Timezone used by Zabbix and PostgreSQL containers."
  type        = string
  default     = "UTC"
}

variable "web_port" {
  description = "Host port for the Zabbix web UI."
  type        = number
  default     = 8180
}

variable "zbx_port" {
  description = "Host port for the Zabbix server."
  type        = number
  default     = 10051
}

variable "agent_hostname" {
  description = "Zabbix Agent 2 hostname."
  type        = string
  default     = "zabbix-host"
}

variable "timescaledb_image" {
  description = "TimescaleDB image."
  type        = string
  default     = "timescale/timescaledb:2.29.3-pg16"
}

variable "zabbix_version" {
  description = "Zabbix image version."
  type        = string
  default     = "8.0.0"
}
