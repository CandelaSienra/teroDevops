variable "cluster_name" {
  description = "Nombre del cluster EKS donde se instala Container Insights"
  type        = string
}

variable "log_retention_days" {
  description = "Días que CloudWatch guarda los logs antes de borrarlos"
  type        = number
  default     = 7
}
