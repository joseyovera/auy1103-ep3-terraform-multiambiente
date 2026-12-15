locals {
  # Mi IP con /32 (trimspace quita el salto de linea que devuelve el servicio)
  mi_ip_cidr = coalesce(var.cidr_admin, format("%s/32", trimspace(data.http.mi_ip.response_body)))

  # Politica de seguridad parametrizada: una regla por cada entrada de var.reglas_administracion
  reglas_admin = {
    for clave, regla in var.reglas_administracion : clave => {
      puerto      = regla.puerto
      descripcion = regla.descripcion
      cidr_blocks = [local.mi_ip_cidr]
      ambientes   = regla.ambientes
    }
  }

  reglas_web = merge({
    http_alb = {
      puerto            = 80
      descripcion       = "HTTP solo desde el ALB web"
      security_group_id = aws_security_group.alb["web"].id
    }
  }, local.reglas_admin)

  reglas_backend = merge({
    http_alb = {
      puerto            = 80
      descripcion       = "HTTP solo desde el ALB de backends"
      security_group_id = aws_security_group.alb["api"].id
    }
  }, local.reglas_admin)
}

module "web_estatico" {
  source = "./modules/servidor"

  nombre         = "${local.prefijo}-web"
  ambiente       = var.environment
  cantidad       = 1
  ami_id         = data.aws_ami.ubuntu.id
  instance_type  = local.tipo_instancia
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = local.es_critico ? module.vpc.private_subnets : module.vpc.public_subnets
  ip_publica     = !local.es_critico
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
  subnet_ids     = local.es_critico ? module.vpc.private_subnets : module.vpc.public_subnets
  ip_publica     = !local.es_critico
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
