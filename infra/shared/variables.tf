variable "aws_region" {
  description = "Región de AWS donde se crean los recursos compartidos"
  type        = string
  default     = "us-east-1"
}

variable "repository_names" {
  description = "Repositorios ECR, uno por microservicio de Tero"
  type        = list(string)
  default = [
    "tero/catalog",
    "tero/carts",
    "tero/orders",
    "tero/checkout",
    "tero/ui",
    "tero/admin",
  ]
}
