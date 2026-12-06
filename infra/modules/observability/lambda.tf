# Lambda de alertas (#25 y #59): recibe las alarmas desde el tema "alarmas",
# busca los errores recientes de la tienda en CloudWatch Logs y publica un aviso
# con ese contexto en el tema "avisos" (llega por mail). Código: lambda/alertas.
#
# AWS Academy: no se pueden crear roles IAM, así que la Lambda usa el LabRole. En
# un entorno real se crearía un rol con solo lo necesario (leer logs y publicar en
# SNS): el principio de mínimo privilegio.

# Empaqueta el código en un .zip (Lambda recibe el código comprimido).
# Solo va handler.py: boto3 ya viene incluido en el entorno de Lambda.
data "archive_file" "alertas" {
  type        = "zip"
  source_file = "${path.module}/../../../lambda/alertas/handler.py"
  output_path = "${path.root}/.terraform/alertas.zip"
}

# Log group de la Lambda: lo crea Terraform para fijar la retención y para que
# el destroy lo borre (misma excepción de cifrado que los de Container Insights).
# nosemgrep: terraform.aws.security.aws-cloudwatch-log-group-unencrypted.aws-cloudwatch-log-group-unencrypted
resource "aws_cloudwatch_log_group" "lambda_alertas" {
  name              = "/aws/lambda/${var.cluster_name}-alertas"
  retention_in_days = var.log_retention_days
}

resource "aws_lambda_function" "alertas" {
  function_name    = "${var.cluster_name}-alertas"
  description      = "Avisa por mail las alarmas de la tienda con los errores recientes de los logs"
  role             = var.lambda_role_arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.alertas.output_path
  source_code_hash = data.archive_file.alertas.output_base64sha256
  timeout          = 30
  memory_size      = 128

  # X-Ray: registra el recorrido de cada ejecución (cuánto tardó cada llamada a
  # CloudWatch Logs y a SNS). Suma trazas a la observabilidad, lo pide Semgrep.
  tracing_config {
    mode = "Active"
  }

  # Excepción justificada (Semgrep): las variables de entorno ya se cifran con claves
  # administradas por AWS y no contienen secretos (nombres de recursos y un link).
  # nosemgrep: terraform.aws.security.aws-lambda-environment-unencrypted.aws-lambda-environment-unencrypted
  environment {
    variables = {
      LOG_GROUP        = aws_cloudwatch_log_group.container_insights["application"].name
      APP_NAMESPACE    = var.app_namespace
      AVISOS_TOPIC_ARN = aws_sns_topic.avisos.arn
      DASHBOARD_URL    = local.dashboard_url
      MINUTOS_ATRAS    = "15"
    }
  }

  depends_on = [aws_cloudwatch_log_group.lambda_alertas]
}

# #59: conectar la Lambda con las alertas.
# 1) Suscribir la Lambda al tema "alarmas": cada mensaje la ejecuta.
resource "aws_sns_topic_subscription" "alarmas_lambda" {
  topic_arn = aws_sns_topic.alarmas.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.alertas.arn
}

# 2) Permiso para que SNS pueda ejecutar la Lambda, y solo desde el tema "alarmas".
resource "aws_lambda_permission" "sns_alarmas" {
  statement_id  = "PermitirSNSAlarmas"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.alertas.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alarmas.arn
}
