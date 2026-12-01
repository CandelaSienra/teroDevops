output "vpc_id" {
  description = "ID de la VPC creada"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs de las subnets públicas, donde se crean los nodos del cluster y el ALB"
  value       = aws_subnet.public[*].id
}
