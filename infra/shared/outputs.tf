output "ecr_repository_urls" {
  description = "URL de cada repositorio ECR, por nombre; el pipeline las usa para subir y bajar las imágenes"
  value       = module.ecr.repository_urls
}
