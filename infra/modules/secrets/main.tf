resource "aws_secretsmanager_secret" "github_webhook" {
  name                    = "${var.name}/github-webhook"
  description             = "GitHub webhook HMAC secret. Set the value through a secure operator workflow after apply."
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = var.recovery_window_days

  tags = var.tags
}
