output "application_log_group" {
  description = "Log group con los logs de los servicios, lo usa la Lambda para buscar los errores de una alerta"
  value       = aws_cloudwatch_log_group.container_insights["application"].name
}
