output "ambiente" {
  description = "Ambiente desplegado"
  value       = upper(var.environment)
}

output "region" {
  description = "Region donde se desplego el ambiente"
  value       = local.region
}

output "tipo_instancia" {
  description = "Tamano de las instancias EC2 de este ambiente"
  value       = local.tipo_instancia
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
  value       = local.es_critico ? format("NAT activo: %s", one(module.vpc.natgw_ids)) : format("NAT deshabilitado en %s", var.environment)
}

output "reglas_administracion" {
  description = "Puertos de administracion habilitados en este ambiente"
  value       = length([for clave, regla in var.reglas_administracion : clave if contains(regla.ambientes, var.environment)]) > 0 ? format("Habilitados desde %s: %s", local.mi_ip_cidr, join(", ", [for clave, regla in var.reglas_administracion : format("%s (%d)", clave, regla.puerto) if contains(regla.ambientes, var.environment)])) : format("Sin puertos de administracion en %s", var.environment)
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
  description = "Resumen de la configuracion de RDS en este ambiente"
  value       = format("Clase: %s | Multi-AZ: %s | deletion_protection: %s | backups: %d dias | acceso externo: %s", aws_db_instance.mysql.instance_class, aws_db_instance.mysql.multi_az, aws_db_instance.mysql.deletion_protection, aws_db_instance.mysql.backup_retention_period, local.db_externo)
}

output "snapshot_final" {
  description = "Nombre del snapshot que se tomara al destruir, o aviso si no habra"
  value       = local.saltar_snapshot ? "Sin snapshot final (conservar_datos = false)" : local.nombre_snapshot
}


output "disco_datos" {
  description = "Disco EBS de datos conectado al sitio estatico"
  value       = format("%s | %d GB | zona %s", aws_ebs_volume.datos.id, aws_ebs_volume.datos.size, aws_ebs_volume.datos.availability_zone)
}

output "alarmas_cpu" {
  description = "Alarmas de CPU creadas, una por backend"
  value       = keys(aws_cloudwatch_metric_alarm.cpu_backend)
}

output "tema_alertas" {
  description = "Tema SNS que recibe las alertas"
  value       = aws_sns_topic.alertas.name
}
