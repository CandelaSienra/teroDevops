variable "repository_names" {
  description = "Nombres de los repositorios ECR a crear, uno por microservicio"
  type        = list(string)
}
