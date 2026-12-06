# Temas de SNS (listas de difusión de mensajes).
# "alarmas": acá publican las alarmas; lo recibe la Lambda (#59).
# "avisos": acá publica la Lambda el mensaje con contexto; llega por mail.

# Excepción justificada (SonarQube S6327, aceptada en Sonar): CloudWatch no puede publicar en un tema
# cifrado con la clave administrada por AWS (alias/aws/sns), y AWS Academy no deja administrar
# la política de una clave propia de KMS. El mensaje solo trae el estado de la alarma.
resource "aws_sns_topic" "alarmas" {
  name = "${var.cluster_name}-alarmas"
}

# Cifrado en reposo con la clave administrada por AWS para SNS (sin costo mensual):
# los mensajes llevan líneas de los logs de la app.
resource "aws_sns_topic" "avisos" {
  name              = "${var.cluster_name}-avisos"
  kms_master_key_id = "alias/aws/sns"
}


# El mail viene de un GitHub Secret (TF_VAR_alert_email): el repo es público.
# AWS manda un correo de confirmación: hay que hacer clic en "Confirm subscription".
resource "aws_sns_topic_subscription" "avisos_mail" {
  topic_arn = aws_sns_topic.avisos.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
