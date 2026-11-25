output "instance_id" {
  description = "EC2 instance ID."
  value       = aws_instance.monitoring.id
}

output "public_ip" {
  description = "Public IP address of the monitoring host."
  value       = aws_instance.monitoring.public_ip
}

output "zabbix_url" {
  description = "Zabbix web UI URL."
  value       = "http://${aws_instance.monitoring.public_ip}:8180"
}

output "ssh_command" {
  description = "SSH command when an EC2 key pair is configured."
  value       = var.ssh_key_name == null ? "SSH disabled: set ssh_key_name to an existing EC2 key pair." : "ssh ubuntu@${aws_instance.monitoring.public_ip}"
}
