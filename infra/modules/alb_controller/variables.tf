variable "cluster_name" {
  description = "Nombre del cluster EKS donde se instala el controller"
  type        = string
}

variable "aws_region" {
  description = "Región de AWS donde el controller crea los balanceadores"
  type        = string
}

variable "vpc_id" {
  description = "ID de la VPC donde el controller crea el ALB, los target groups y los security groups"
  type        = string
}
