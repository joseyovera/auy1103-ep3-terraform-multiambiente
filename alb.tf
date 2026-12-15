locals {
  albs = {
    web = { descripcion = "Sitio estatico", health_path = "/" }
    api = { descripcion = "Backends Docker", health_path = "/" }
  }

  # Nombres de maximo 32 caracteres y sin guion al final
  nombre_alb = { for clave, alb in local.albs : clave => trim(substr(format("%s-%s", local.prefijo, clave), 0, 32), "-") }
  nombre_tg  = { for clave, alb in local.albs : clave => trim(substr(format("%s-%s-tg", local.prefijo, clave), 0, 32), "-") }
}

resource "aws_security_group" "alb" {
  for_each = local.albs

  name        = "${local.prefijo}-${each.key}-alb-sg"
  description = "ALB ${each.value.descripcion}"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "HTTP desde internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.cidrs_permitidos_http
  }

  egress {
    description = "Salida hacia los servidores"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_lb" "this" {
  for_each = local.albs

  name               = local.nombre_alb[each.key]
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb[each.key].id]
  subnets            = module.vpc.public_subnets

  lifecycle {
    precondition {
      condition     = terraform.workspace == var.environment
      error_message = "El workspace actual no coincide con var.environment. Usa: terraform workspace select <ambiente>."
    }
  }
}

resource "aws_lb_target_group" "this" {
  for_each = local.albs

  name        = local.nombre_tg[each.key]
  port        = 80
  protocol    = "HTTP"
  vpc_id      = module.vpc.vpc_id
  target_type = "instance"

  health_check {
    path                = each.value.health_path
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200"
  }
}

resource "aws_lb_listener" "this" {
  for_each = local.albs

  load_balancer_arn = aws_lb.this[each.key].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this[each.key].arn
  }
}
