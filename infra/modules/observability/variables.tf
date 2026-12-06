variable "cluster_name" {
  description = "Nombre del cluster EKS donde se instala Container Insights"
  type        = string
}

variable "log_retention_days" {
  description = "Días que CloudWatch guarda los logs antes de borrarlos"
  type        = number
  default     = 7
}


variable "alert_email" {
  description = "Mail suscripto al tema de avisos"
  type        = string
  sensitive   = true
}

variable "app_namespace" {
  description = "Namespace de Kubernetes donde corre la tienda"
  type        = string
  default     = "tero"
}


variable "lambda_role_arn" {
  description = "Rol con el que corre la Lambda (en AWS Academy, el LabRole)"
  type        = string
}
