locals {
    log_groups = ["application", "dataplane", "host", "performance", "prometheus"]
}

# Excepción justificada (Semgrep): los logs ya se cifran en reposo con claves administradas
# por AWS y no contienen secretos. Una clave propia de KMS agrega costo y en AWS Academy no
# se puede administrar su política, en un entorno real se usaría una clave propia.
# nosemgrep: terraform.aws.security.aws-cloudwatch-log-group-unencrypted.aws-cloudwatch-log-group-unencrypted
resource "aws_cloudwatch_log_group" "container_insights" {
  for_each          = toset(local.log_groups)
  name              = "/aws/containerinsights/${var.cluster_name}/${each.key}"
  retention_in_days = var.log_retention_days
}

resource "aws_eks_addon" "cloudwatch" {
  cluster_name = var.cluster_name
  addon_name   = "amazon-cloudwatch-observability"

  depends_on = [aws_cloudwatch_log_group.container_insights]
}
