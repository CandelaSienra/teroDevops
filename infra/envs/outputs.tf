output "cluster_name" {
  description = "Nombre del cluster EKS del ambiente"
  value       = module.eks.cluster_name
}

output "kubeconfig_command" {
  description = "Comando para conectar kubectl a este cluster"
  value       = "aws eks update-kubeconfig --region us-east-1 --name ${module.eks.cluster_name}"
}


output "dashboard_url" {
  description = "Link al dashboard de CloudWatch del ambiente"
  value       = module.observability.dashboard_url
}
