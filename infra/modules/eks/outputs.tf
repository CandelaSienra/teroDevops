output "cluster_name" {
  description = "Nombre del cluster EKS"
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "Dirección del API server del cluster, por donde entran las órdenes de kubectl y Helm"
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_ca_certificate" {
  description = "Certificado del cluster (en base64), para verificar que la conexión es con este cluster"
  value       = aws_eks_cluster.this.certificate_authority[0].data
}
