module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${local.prefijo}-vpc"
  cidr = var.vpc_cidr
  azs  = local.zonas

  public_subnets   = local.subredes_publicas
  database_subnets = local.subredes_datos
  private_subnets  = local.subredes_privadas

  # Grupo de subredes para RDS y ruta a internet para conectarse desde DBeaver
  create_database_subnet_group           = var.crear_subred_datos
  create_database_subnet_route_table     = var.crear_subred_datos
  create_database_internet_gateway_route = var.crear_subred_datos

  # NAT Gateway: solo en prod, y uno solo
  enable_nat_gateway = local.es_critico
  single_nat_gateway = true

  enable_dns_hostnames = true
  enable_dns_support   = true
}
