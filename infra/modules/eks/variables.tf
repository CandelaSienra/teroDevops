variable "cluster_name" {
  description = "Nombre del cluster EKS"
  type        = string
}

variable "kubernetes_version" {
  description = "Versión de Kubernetes del cluster"
  type        = string
}

variable "cluster_role_arn" {
  description = "ARN del rol IAM que usa el cluster (en AWS Academy, el LabRole)"
  type        = string
}

variable "node_role_arn" {
  description = "ARN del rol IAM que usan los nodos (en AWS Academy, el LabRole)"
  type        = string
}

variable "subnet_ids" {
  description = "IDs de las subnets donde se crean el cluster y los nodos"
  type        = list(string)
}

variable "node_group_name" {
  description = "Nombre del grupo de nodos"
  type        = string
}

variable "instance_types" {
  description = "Tipos de instancia de los nodos"
  type        = list(string)
}

variable "node_desired_size" {
  description = "Cantidad deseada de nodos"
  type        = number
}

variable "node_min_size" {
  description = "Cantidad mínima de nodos"
  type        = number
}

variable "node_max_size" {
  description = "Cantidad máxima de nodos"
  type        = number
}
