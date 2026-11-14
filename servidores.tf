locals {
  # Mi IP con /32 (trimspace quita el salto de linea que devuelve el servicio)
  mi_ip_cidr = format("%s/32", trimspace(data.http.mi_ip.response_body))

  reglas_web = {
    http_alb = {
      puerto            = 80
      descripcion       = "HTTP solo desde el ALB web"
      security_group_id = aws_security_group.alb["web"].id
    }
    ssh_admin = {
      puerto      = 22
      descripcion = "SSH de administracion desde la IP del estudiante"
      cidr_blocks = [local.mi_ip_cidr]
      ambientes   = ["dev"]
    }
  }

  reglas_backend = {
    http_alb = {
      puerto            = 80
      descripcion       = "HTTP solo desde el ALB de backends"
      security_group_id = aws_security_group.alb["api"].id
    }
    ssh_admin = {
      puerto      = 22
      descripcion = "SSH de administracion desde la IP del estudiante"
      cidr_blocks = [local.mi_ip_cidr]
      ambientes   = ["dev"]
    }
  }
}

module "web_estatico" {
  source = "./modules/servidor"

  nombre         = "${local.prefijo}-web"
  ambiente       = var.environment
  cantidad       = 1
  ami_id         = data.aws_ami.ubuntu.id
  instance_type  = local.tipo_instancia
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = local.es_prod ? module.vpc.private_subnets : module.vpc.public_subnets
  ip_publica     = !local.es_prod
  user_data      = local.user_data_estatico
  reglas_ingress = local.reglas_web
}

module "backends" {
  source = "./modules/servidor"

  nombre         = "${local.prefijo}-backend"
  ambiente       = var.environment
  cantidad       = local.cantidad_backends
  ami_id         = data.aws_ami.ubuntu.id
  instance_type  = local.tipo_instancia
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = local.es_prod ? module.vpc.private_subnets : module.vpc.public_subnets
  ip_publica     = !local.es_prod
  user_data      = local.user_data_backend
  reglas_ingress = local.reglas_backend
}

# Registro de las instancias en su target group
locals {
  destinos = merge(
    { for i, id in module.web_estatico.instance_ids : "web-${i}" => { alb = "web", id = id } },
    { for i, id in module.backends.instance_ids : "api-${i}" => { alb = "api", id = id } }
  )
}

resource "aws_lb_target_group_attachment" "this" {
  for_each = local.destinos

  target_group_arn = aws_lb_target_group.this[each.value.alb].arn
  target_id        = each.value.id
  port             = 80
}
