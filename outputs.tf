output "ambiente" {
  description = "Ambiente desplegado"
  value       = upper(var.environment)
}

output "url_sitio_web" {
  description = "URL del sitio estatico"
  value       = format("http://%s", aws_lb.this["web"].dns_name)
}

output "url_backends" {
  description = "URL del ALB de los backends"
  value       = format("http://%s", aws_lb.this["api"].dns_name)
}

output "zonas_usadas" {
  description = "Zonas de disponibilidad elegidas con slice()"
  value       = local.zonas
}

output "subredes_publicas" {
  description = "CIDR de las subredes publicas calculadas con cidrsubnet()"
  value       = local.subredes_publicas
}

output "subredes_datos" {
  description = "CIDR de las subredes de datos, o aviso si no se crearon"
  value       = var.crear_subred_datos ? join(", ", local.subredes_datos) : "Subredes de datos deshabilitadas"
}

output "nat_gateway" {
  description = "Estado del NAT Gateway segun el ambiente"
  value       = local.es_prod ? format("NAT activo: %s", one(module.vpc.natgw_ids)) : format("NAT deshabilitado en %s", var.environment)
}

output "regla_ssh" {
  description = "Estado de la regla de administracion por SSH"
  value       = contains(local.reglas_web.ssh_admin.ambientes, var.environment) ? format("SSH habilitado desde %s", local.mi_ip_cidr) : format("SSH deshabilitado en %s", var.environment)
}

output "backends_ids" {
  description = "IDs de las instancias backend"
  value       = module.backends.instance_ids
}

output "rds_endpoint" {
  description = "Direccion para conectarse a MySQL"
  value       = aws_db_instance.mysql.address
}

output "db_usuario" {
  description = "Usuario administrador de MySQL"
  value       = aws_db_instance.mysql.username
}

output "db_password" {
  description = "Contrasena de MySQL"
  value       = random_password.db.result
  sensitive   = true
}

output "rds_proteccion" {
  description = "Resumen de la proteccion de RDS en este ambiente"
  value       = format("Multi-AZ: %s | deletion_protection: %s | backups: %d dias", aws_db_instance.mysql.multi_az, aws_db_instance.mysql.deletion_protection, aws_db_instance.mysql.backup_retention_period)
}

output "snapshot_final" {
  description = "Nombre del snapshot que se tomara al destruir, o aviso si no habra"
  value       = local.saltar_snapshot ? "Sin snapshot final (conservar_datos = false)" : local.nombre_snapshot
}
