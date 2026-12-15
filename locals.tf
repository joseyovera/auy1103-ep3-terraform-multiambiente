locals {
  # ---------- 1. Convencion de nombres ----------
  # Ejemplo: "kuntur-vientosur-dev". Sin espacios ni mayusculas.
  prefijo = replace(lower(trimspace(format("%s-%s-%s", var.empresa, var.proyecto, var.environment))), " ", "-")

  # ---------- 2. Region, tamanos y acceso (desde variables) ----------
  region         = coalesce(var.region, lookup(var.regiones, var.environment, "us-east-1"))
  tipo_instancia = lookup(var.tamanos_instancia, var.environment, "t3.micro")
  clase_db       = lookup(var.clases_db, var.environment, "db.t3.micro")
  db_externo     = lookup(var.acceso_db_externo, var.environment, false)

  # ---------- 3. Etiquetas comunes ----------
  tags_base = {
    Environment = upper(var.environment)
    Project     = format("%s-%s", var.empresa, var.proyecto)
    Asignatura  = "AUY1103"
    Region      = local.region
  }

  tags_comunes = merge(local.tags_base, {
    Owner = title(join(", ", var.integrantes))
  })

  # ---------- 4. Configuracion por ambiente ----------
  es_prod = var.environment == "prod"

  # staging y prod son ambientes criticos: NAT y servidores en subredes privadas
  es_critico = contains(["staging", "prod"], var.environment)

  config = {
    dev = {
      backends          = 2
      zonas             = 2
      retencion_backups = 1
    }
    qa = {
      backends          = 3
      zonas             = 2
      retencion_backups = 3
    }
    staging = {
      backends          = 3
      zonas             = 3
      retencion_backups = 5
    }
    prod = {
      backends          = 4
      zonas             = 3
      retencion_backups = 7
    }
  }

  # Valores del ambiente elegido, cada uno con lookup() y un valor por defecto
  cfg               = local.config[var.environment]
  cantidad_backends = lookup(local.cfg, "backends", 2)
  retencion_backups = lookup(local.cfg, "retencion_backups", 1)

  # Si la variable viene vacia (null), se usa la cantidad del ambiente
  cantidad_zonas = coalesce(var.cantidad_zonas, lookup(local.cfg, "zonas", 2))
}

locals {
  # ---------- 4. Red ----------
  # Primeras N zonas disponibles (2 en dev/qa, 3 en prod)
  zonas = slice(data.aws_availability_zones.disponibles.names, 0, local.cantidad_zonas)

  # Una subred publica por zona: porciones 0, 1, 2
  subredes_publicas = [for i, zona in local.zonas : cidrsubnet(var.vpc_cidr, 4, i)]

  # Subredes de datos solo si se piden: porciones 8, 9, 10
  subredes_datos = var.crear_subred_datos ? [for i, zona in local.zonas : cidrsubnet(var.vpc_cidr, 4, i + 8)] : []

  # Subredes privadas solo en prod: porciones 4, 5, 6
  subredes_privadas = local.es_critico ? [for i, zona in local.zonas : cidrsubnet(var.vpc_cidr, 4, i + 4)] : []
}

locals {
  # ---------- 5. user_data con plantillas ----------
  user_data_estatico = templatefile("${path.module}/templates/estatico.sh.tftpl", {
    prefijo     = local.prefijo
    ambiente    = upper(var.environment)
    titulo      = title(format("%s %s", var.empresa, var.proyecto))
    integrantes = [for persona in var.integrantes : title(persona)]
  })

  user_data_backend = templatefile("${path.module}/templates/backend.sh.tftpl", {
    prefijo  = local.prefijo
    ambiente = upper(var.environment)
    imagen   = "nginxdemos/hello"
  })
}
