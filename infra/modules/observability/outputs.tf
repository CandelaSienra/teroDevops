output "application_log_group" {
  description = "Log group con los logs de los servicios, lo usa la Lambda para buscar los errores de una alerta"
  value       = aws_cloudwatch_log_group.container_insights["application"].name
}


output "alarmas_topic_arn" {
  description = "Tema de SNS donde publican las alarmas, la Lambda se suscribe acá"
  value       = aws_sns_topic.alarmas.arn
}

output "avisos_topic_arn" {
  description = "Tema de SNS donde la Lambda publica el aviso con contexto (llega por mail)"
  value       = aws_sns_topic.avisos.arn
}


output "dashboard_url" {
  description = "Link al dashboard de CloudWatch del ambiente"
  value       = "https://${local.region}.console.aws.amazon.com/cloudwatch/home?region=${local.region}#dashboards/dashboard/${aws_cloudwatch_dashboard.tero.dashboard_name}"
}
