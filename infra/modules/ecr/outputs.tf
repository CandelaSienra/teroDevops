output "repository_urls" {
  description = "URL de cada repositorio ECR, por nombre; el pipeline las usa para subir las imágenes"
  value       = { for name, repo in aws_ecr_repository.this : name => repo.repository_url }
}
