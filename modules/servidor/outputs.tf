output "instance_ids" {
  description = "IDs de las instancias creadas"
  value       = aws_instance.this[*].id
}

output "private_ips" {
  description = "IPs privadas de las instancias"
  value       = aws_instance.this[*].private_ip
}

output "public_ips" {
  description = "IPs publicas de las instancias"
  value       = aws_instance.this[*].public_ip
}

output "security_group_id" {
  description = "ID del security group del servidor"
  value       = aws_security_group.this.id
}


output "availability_zones" {
  description = "Zona de disponibilidad de cada instancia"
  value       = aws_instance.this[*].availability_zone
}
