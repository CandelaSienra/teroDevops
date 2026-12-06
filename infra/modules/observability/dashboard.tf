# Dashboard de CloudWatch del ambiente (#50): estado de las alarmas, salud de
# los servicios (Container Insights), pedidos por servicio (/metrics de la app)
# y últimos errores en los logs. Los gráficos usan consultas de Metrics Insights
# (SELECT ... GROUP BY) que dibujan una línea por servicio automáticamente.
data "aws_region" "current" {}

locals {
  region = data.aws_region.current.region

  # Filtro común: solo este cluster y el namespace de la tienda
  filtro = "WHERE ClusterName = '${var.cluster_name}' AND Namespace = '${var.app_namespace}'"
  pods   = "SCHEMA(ContainerInsights, ClusterName, Namespace, PodName) ${local.filtro}"
  svcs   = "SCHEMA(ContainerInsights, ClusterName, Namespace, Service) ${local.filtro}"
  # Link al dashboard: lo usan el output y la Lambda (va en el mail de cada alerta)
  dashboard_url = "https://${local.region}.console.aws.amazon.com/cloudwatch/home?region=${local.region}#dashboards/dashboard/${var.cluster_name}-tero"
}

resource "aws_cloudwatch_dashboard" "tero" {
  dashboard_name = "${var.cluster_name}-tero"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "alarm"
        x      = 0
        y      = 0
        width  = 24
        height = 3
        properties = {
          title = "Estado de las alarmas"
          alarms = [
            aws_cloudwatch_metric_alarm.tienda_sin_pods.arn,
            aws_cloudwatch_metric_alarm.servicio_en_reinicio.arn,
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 3
        width  = 12
        height = 6
        properties = {
          title   = "CPU por servicio (%)"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "cpu", expression = "SELECT AVG(pod_cpu_utilization) FROM ${local.pods} GROUP BY PodName" }]]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 3
        width  = 12
        height = 6
        properties = {
          title   = "Memoria por servicio (%)"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "mem", expression = "SELECT AVG(pod_memory_utilization) FROM ${local.pods} GROUP BY PodName" }]]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 9
        width  = 12
        height = 6
        properties = {
          title   = "Pods corriendo por servicio"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "running", expression = "SELECT MIN(service_number_of_running_pods) FROM ${local.svcs} GROUP BY Service" }]]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 9
        width  = 12
        height = 6
        properties = {
          title   = "Reinicios de contenedores"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "restarts", expression = "SELECT MAX(pod_number_of_container_restarts) FROM ${local.pods} GROUP BY PodName" }]]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 15
        width  = 12
        height = 6
        properties = {
          title   = "Pedidos por minuto: catalog y orders (por código de respuesta)"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "gin", expression = "SELECT SUM(gin_requests_total) FROM SCHEMA(\"ContainerInsights/Prometheus\", ClusterName, Namespace, Service, code) ${local.filtro} GROUP BY Service, code" }]]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 15
        width  = 12
        height = 6
        properties = {
          title   = "Pedidos por minuto: carts (por tipo de respuesta)"
          region  = local.region
          view    = "timeSeries"
          period  = 60
          metrics = [[{ id = "carts", expression = "SELECT SUM(http_requests_total) FROM SCHEMA(\"ContainerInsights/Prometheus\", ClusterName, Namespace, Service, status) ${local.filtro} GROUP BY Service, status" }]]
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 21
        width  = 24
        height = 6
        properties = {
          title  = "Últimos errores en los logs de la tienda"
          region = local.region
          view   = "table"
          query  = "SOURCE '${aws_cloudwatch_log_group.container_insights["application"].name}' | fields @timestamp, kubernetes.container_name as servicio, log | filter kubernetes.namespace_name = '${var.app_namespace}' and log like /(?i)error/ | sort @timestamp desc | limit 20"
        }
      },
    ]
  })
}
