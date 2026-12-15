# ---------- Ambiente y region ----------
variable "environment" {
  description = "Ambiente a desplegar: dev, qa, staging o prod"
  type        = string

  validation {
    condition     = contains(["dev", "qa", "staging", "prod"], var.environment)
    error_message = "El ambiente debe ser dev, qa, staging o prod."
  }
}

variable "regiones" {
  description = "Region de despliegue de cada ambiente"
  type        = map(string)
  default = {
    dev     = "us-east-1"
    qa      = "us-east-1"
    staging = "us-west-2"
    prod    = "us-west-2"
  }

  validation {
    condition     = alltrue([for r in values(var.regiones) : contains(["us-east-1", "us-west-2"], r)])
    error_message = "Todas las regiones deben ser us-east-1 o us-west-2 (las habilitadas en AWS Academy)."
  }
}

variable "region" {
  description = "Region que reemplaza a la del mapa regiones. null usa la del ambiente"
  type        = string
  default     = null

  validation {
    condition     = var.region == null ? true : contains(["us-east-1", "us-west-2"], var.region)
    error_message = "La region debe ser us-east-1 o us-west-2 (las habilitadas en AWS Academy)."
  }
}

# ---------- Tamanos ----------
variable "tamanos_instancia" {
  description = "Tipo de instancia EC2 de cada ambiente"
  type        = map(string)
  default = {
    dev     = "t3.micro"
    qa      = "t3.micro"
    staging = "t3.small"
    prod    = "t3.small"
  }

  validation {
    condition     = alltrue([for t in values(var.tamanos_instancia) : can(regex("^t3\\.(micro|small|medium)$", t))])
    error_message = "Los tamanos permitidos son t3.micro, t3.small o t3.medium."
  }
}

variable "clases_db" {
  description = "Clase de instancia RDS de cada ambiente"
  type        = map(string)
  default = {
    dev     = "db.t3.micro"
    qa      = "db.t3.micro"
    staging = "db.t3.micro"
    prod    = "db.t3.small"
  }

  validation {
    condition     = alltrue([for c in values(var.clases_db) : can(regex("^db\\.t3\\.(micro|small|medium)$", c))])
    error_message = "Las clases permitidas son db.t3.micro, db.t3.small o db.t3.medium."
  }
}

# ---------- Politicas de seguridad ----------
variable "cidrs_permitidos_http" {
  description = "Rangos de IP que pueden entrar por HTTP a los balanceadores"
  type        = list(string)
  default     = ["0.0.0.0/0"]

  validation {
    condition     = length(var.cidrs_permitidos_http) > 0 && alltrue([for c in var.cidrs_permitidos_http : can(cidrhost(c, 0))])
    error_message = "cidrs_permitidos_http debe tener al menos un CIDR valido."
  }
}

variable "reglas_administracion" {
  description = "Puertos de administracion abiertos solo a la IP del estudiante, y en que ambientes existen"
  type = map(object({
    puerto      = number
    descripcion = string
    ambientes   = list(string)
  }))
  default = {
    ssh = {
      puerto      = 22
      descripcion = "SSH de administracion desde la IP del estudiante"
      ambientes   = ["dev"]
    }
  }

  validation {
    condition     = alltrue(flatten([for r in values(var.reglas_administracion) : [for a in r.ambientes : contains(["dev", "qa", "staging", "prod"], a)]]))
    error_message = "Cada regla solo puede indicar los ambientes dev, qa, staging o prod."
  }
}

variable "acceso_db_externo" {
  description = "Por ambiente, si la base acepta conexiones desde la IP del estudiante (DBeaver)"
  type        = map(bool)
  default = {
    dev     = true
    qa      = true
    staging = false
    prod    = false
  }
}


variable "cidr_admin" {
  description = "CIDR fijo para administracion (SSH y DBeaver). null detecta la IP publica automaticamente"
  type        = string
  default     = null

  validation {
    condition     = var.cidr_admin == null ? true : can(cidrhost(var.cidr_admin, 0))
    error_message = "cidr_admin debe ser un CIDR valido, por ejemplo 200.1.2.3/32."
  }
}

# ---------- Nombres ----------
variable "empresa" {
  description = "Nombre corto de la empresa, usado en el prefijo de los recursos"
  type        = string
  default     = "kuntur"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,11}$", var.empresa))
    error_message = "La empresa debe tener entre 3 y 12 caracteres, solo minusculas y numeros, y empezar con letra."
  }
}

variable "proyecto" {
  description = "Nombre corto del proyecto, usado en el prefijo de los recursos"
  type        = string
  default     = "vientosur"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,11}$", var.proyecto))
    error_message = "El proyecto debe tener entre 3 y 12 caracteres, solo minusculas y numeros, y empezar con letra."
  }
}

variable "integrantes" {
  description = "Nombres de los integrantes, se muestran en la pagina web y en la etiqueta Owner"
  type        = list(string)
  default     = ["jose yovera"]
}

# ---------- Red ----------
variable "vpc_cidr" {
  description = "Rango de red de la VPC, entre /16 y /20"
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && try(tonumber(split("/", var.vpc_cidr)[1]) >= 16 && tonumber(split("/", var.vpc_cidr)[1]) <= 20, false)
    error_message = "vpc_cidr debe ser un CIDR valido entre /16 y /20, por ejemplo 10.0.0.0/16."
  }
}

variable "cantidad_zonas" {
  description = "Zonas de disponibilidad a usar (2 o 3). Si es null, se usa el valor del ambiente"
  type        = number
  default     = null

  validation {
    condition     = var.cantidad_zonas == null ? true : (var.cantidad_zonas >= 2 && var.cantidad_zonas <= 3)
    error_message = "cantidad_zonas debe ser 2 o 3."
  }
}

variable "crear_subred_datos" {
  description = "Si es true, se crean subredes dedicadas para la base de datos"
  type        = bool
  default     = true
}

# ---------- Datos ----------
variable "conservar_datos" {
  description = "En dev, si es true se toma un snapshot final de RDS antes de destruirla"
  type        = bool
  default     = false
}

variable "snapshot_restauracion" {
  description = "Identificador del snapshot desde el que se restaura RDS. null para crear la base vacia"
  type        = string
  default     = null
}
