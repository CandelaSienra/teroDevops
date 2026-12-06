# Alarma 1: la tienda no tiene pods corriendo (los clientes no pueden entrar).
# Se mira cada minuto; tienen que fallar 2 minutos seguidos (un reinicio normal
# durante un deploy no la dispara). Sin datos = no hay pods que reporten = falla.
resource "aws_cloudwatch_metric_alarm" "tienda_sin_pods" {
  alarm_name        = "${var.cluster_name}-tienda-sin-pods"
  alarm_description = "La tienda (Service ui) no tiene pods corriendo. Procedimiento: docs/runbooks/tienda-sin-pods.md"

  namespace   = "ContainerInsights"
  metric_name = "service_number_of_running_pods"
  dimensions = {
    ClusterName = var.cluster_name
    Namespace   = var.app_namespace
    Service     = "ui"
  }

  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"

  alarm_actions = [aws_sns_topic.alarmas.arn]
  ok_actions    = [aws_sns_topic.alarmas.arn]
}

# Alarma 2: algún servicio se reinicia una y otra vez (CrashLoopBackOff).
# Suma todos los servicios del namespace con una consulta de Metrics Insights.
# Sin datos = no hay contenedores fallando.
resource "aws_cloudwatch_metric_alarm" "servicio_en_reinicio" {
  alarm_name        = "${var.cluster_name}-servicio-en-reinicio"
  alarm_description = "Hay contenedores en CrashLoopBackOff en el namespace ${var.app_namespace}. Procedimiento: docs/runbooks/servicio-en-reinicio.md"

  evaluation_periods  = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  metric_query {
    id          = "crashloop"
    return_data = true
    period      = 60
    expression  = "SELECT SUM(pod_container_status_waiting_reason_crash_loop_back_off) FROM SCHEMA(ContainerInsights, ClusterName, Namespace, PodName) WHERE ClusterName = '${var.cluster_name}' AND Namespace = '${var.app_namespace}'"
  }

  alarm_actions = [aws_sns_topic.alarmas.arn]
  ok_actions    = [aws_sns_topic.alarmas.arn]
}
