output "web_url" {
  description = "Local Zabbix web UI URL."
  value       = "http://localhost:${var.web_port}"
}

output "container_names" {
  description = "Containers managed by the local Terraform configuration."
  value = [
    docker_container.db.name,
    docker_container.server.name,
    docker_container.web.name,
    docker_container.agent.name,
  ]
}
