# Temas de SNS (listas de difusión de mensajes).
# "alarmas": acá publican las alarmas; lo recibe la Lambda (#59).
# "avisos": acá publica la Lambda el mensaje con contexto; llega por mail.
resource "aws_sns_topic" "alarmas" {
  name = "${var.cluster_name}-alarmas"
}

resource "aws_sns_topic" "avisos" {
  name = "${var.cluster_name}-avisos"
}

# El mail viene de un GitHub Secret (TF_VAR_alert_email): el repo es público.
# AWS manda un correo de confirmación: hay que hacer clic en "Confirm subscription".
resource "aws_sns_topic_subscription" "avisos_mail" {
  topic_arn = aws_sns_topic.avisos.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
