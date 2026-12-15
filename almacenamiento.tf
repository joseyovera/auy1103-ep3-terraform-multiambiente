locals {
  # Tamano del disco de datos segun el ambiente (GB)
  disco_datos_gb = lookup({
    dev     = 8
    qa      = 8
    staging = 20
    prod    = 50
  }, var.environment, 8)
}

# Disco EBS adicional para el sitio estatico, en la misma zona que la instancia
resource "aws_ebs_volume" "datos" {
  availability_zone = one(module.web_estatico.availability_zones)
  size              = local.disco_datos_gb
  type              = "gp3"
  encrypted         = true

  tags = {
    Name = format("%s-web-datos", local.prefijo)
  }
}

# Conexion del disco a la instancia del sitio estatico
resource "aws_volume_attachment" "datos" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.datos.id
  instance_id = one(module.web_estatico.instance_ids)
}
