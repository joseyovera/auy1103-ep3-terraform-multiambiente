variable "nombre" {
  description = "Prefijo para el nombre del security group y de las instancias"
  type        = string
}

variable "ambiente" {
  description = "Ambiente actual, para filtrar las reglas de ingreso"
  type        = string
}

variable "cantidad" {
  description = "Cantidad de instancias a crear"
  type        = number
  default     = 1
}

variable "ami_id" {
  description = "ID de la AMI de las instancias"
  type        = string
}

variable "instance_type" {
  description = "Tipo de instancia EC2"
  type        = string
}

variable "vpc_id" {
  description = "VPC donde se crea el security group"
  type        = string
}

variable "subnet_ids" {
  description = "Subredes donde se reparten las instancias"
  type        = list(string)
}

variable "user_data" {
  description = "Script que se ejecuta al encender cada instancia"
  type        = string
  default     = null
}

variable "reglas_ingress" {
  description = "Reglas de entrada. Cada una indica en que ambientes existe"
  type = map(object({
    puerto            = number
    descripcion       = string
    security_group_id = optional(string)
    cidr_blocks       = optional(list(string))
    ambientes         = optional(list(string), ["dev", "qa", "prod"])
  }))
  default = {}
}

variable "tags" {
  description = "Etiquetas adicionales"
  type        = map(string)
  default     = {}
}

variable "ip_publica" {
  description = "Si es true, las instancias reciben IP publica"
  type        = bool
  default     = true
}
