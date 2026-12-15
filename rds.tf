locals {
  # Snapshot final: dev segun conservar_datos; qa, staging y prod siempre
  saltar_snapshot = !(var.environment != "dev" || var.conservar_datos)
  nombre_snapshot = format("%s-final-%s", local.prefijo, random_id.snapshot.hex)
}

resource "random_password" "db" {
  length           = 16
  special          = true
  override_special = "!#%^*-_=+"
}

# Sufijo nuevo cada vez que se crea la base, para no repetir el nombre del snapshot
resource "random_id" "snapshot" {
  byte_length = 3
}

resource "aws_security_group" "rds" {
  name        = "${local.prefijo}-rds-sg"
  description = "MySQL desde los backends y, segun el ambiente, desde la IP del estudiante"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description     = "MySQL desde los backends"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [module.backends.security_group_id]
  }

  # Regla condicional: solo existe si el ambiente permite acceso externo a la base
  dynamic "ingress" {
    for_each = local.db_externo ? [local.mi_ip_cidr] : []

    content {
      description = "MySQL desde la IP del estudiante (DBeaver)"
      from_port   = 3306
      to_port     = 3306
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Si NO hay subredes de datos, la base usa las publicas (count condicional)
resource "aws_db_subnet_group" "publicas" {
  count = var.crear_subred_datos ? 0 : 1

  name       = "${local.prefijo}-db-publicas"
  subnet_ids = module.vpc.public_subnets
}

resource "aws_db_instance" "mysql" {
  identifier        = "${local.prefijo}-mysql"
  engine            = "mysql"
  engine_version    = "8.0"
  instance_class    = local.clase_db
  allocated_storage = 20

  db_name  = var.proyecto
  username = format("%s_admin", var.empresa)
  password = random_password.db.result

  # Restauracion: null crea la base vacia; un ID la restaura desde ese snapshot
  snapshot_identifier = var.snapshot_restauracion

  db_subnet_group_name   = var.crear_subred_datos ? module.vpc.database_subnet_group_name : one(aws_db_subnet_group.publicas[*].name)
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = local.db_externo

  # Proteccion segun el ambiente
  multi_az                = local.es_prod ? true : false
  deletion_protection     = local.es_prod ? true : false
  backup_retention_period = local.retencion_backups

  skip_final_snapshot       = local.saltar_snapshot
  final_snapshot_identifier = local.saltar_snapshot ? null : local.nombre_snapshot

  apply_immediately = true
}
