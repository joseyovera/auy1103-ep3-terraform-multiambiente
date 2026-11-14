resource "aws_security_group" "this" {
  name        = "${var.nombre}-sg"
  description = "Security group de ${var.nombre}"
  vpc_id      = var.vpc_id

  # Solo se crean las reglas cuyo campo "ambientes" incluye el ambiente actual
  dynamic "ingress" {
    for_each = { for clave, regla in var.reglas_ingress : clave => regla if contains(regla.ambientes, var.ambiente) }

    content {
      description     = ingress.value.descripcion
      from_port       = ingress.value.puerto
      to_port         = ingress.value.puerto
      protocol        = "tcp"
      security_groups = ingress.value.security_group_id == null ? [] : [ingress.value.security_group_id]
      cidr_blocks     = ingress.value.cidr_blocks == null ? [] : ingress.value.cidr_blocks
    }
  }

  egress {
    description = "Salida a internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "${var.nombre}-sg" })
}

resource "aws_instance" "this" {
  count = var.cantidad

  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = element(var.subnet_ids, count.index)
  vpc_security_group_ids      = [aws_security_group.this.id]
  associate_public_ip_address = var.ip_publica
  user_data                   = var.user_data
  user_data_replace_on_change = true

  tags = merge(var.tags, { Name = format("%s-%02d", var.nombre, count.index + 1) })

  lifecycle {
    precondition {
      condition     = !(var.ambiente == "prod" && endswith(var.instance_type, ".micro"))
      error_message = "En prod no se permiten instancias micro."
    }
  }
}
