variable "region" {
  description = "Region de AWS donde se despliega la infraestructura"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Ambiente a desplegar: dev, qa o prod"
  type        = string

  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "El ambiente debe ser dev, qa o prod."
  }
}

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
