variable "vpc_name" {
  description = "El nombre de la VPC"
  type        = string
}

variable "vpc_cidr_block" {
  description = "El bloque CIDR para la VPC"
  type        = string
}

variable "public_subnet_cidr_blocks" {
  description = "Los bloques CIDR para las subredes públicas"
  type        = list(string)
}

variable "azs" {
  description = "Las zonas de disponibilidad para la VPC"
  type        = list(string)
}

variable "cluster_name" {
  description = "El nombre del cluster EKS"
  type        = string
}
