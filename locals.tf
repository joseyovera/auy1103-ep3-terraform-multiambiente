locals {
  # ---------- 1. Convencion de nombres ----------
  # Ejemplo: "kuntur-vientosur-dev". Sin espacios ni mayusculas.
  prefijo = replace(lower(trimspace(format("%s-%s-%s", var.empresa, var.proyecto, var.environment))), " ", "-")

  # ---------- 2. Etiquetas comunes ----------
  tags_base = {
    Environment = upper(var.environment)
    Project     = format("%s-%s", var.empresa, var.proyecto)
    Asignatura  = "AUY1103"
  }

  tags_comunes = merge(local.tags_base, {
    Owner = title(join(", ", var.integrantes))
  })

  # ---------- 3. Configuracion por ambiente ----------
  es_prod = var.environment == "prod"

  config = {
    dev = {
      backends          = 2
      instance_type     = "t3.micro"
      zonas             = 2
      retencion_backups = 1
    }
    qa = {
      backends          = 3
      instance_type     = "t3.micro"
      zonas             = 2
      retencion_backups = 3
    }
    prod = {
      backends          = 4
      instance_type     = "t3.small"
      zonas             = 3
      retencion_backups = 7
    }
  }

  # Valores del ambiente elegido, cada uno con lookup() y un valor por defecto
  cfg               = local.config[var.environment]
  cantidad_backends = lookup(local.cfg, "backends", 2)
  tipo_instancia    = lookup(local.cfg, "instance_type", "t3.micro")
  retencion_backups = lookup(local.cfg, "retencion_backups", 1)

  # Si la variable viene vacia (null), se usa la cantidad del ambiente
  cantidad_zonas = coalesce(var.cantidad_zonas, lookup(local.cfg, "zonas", 2))
}
