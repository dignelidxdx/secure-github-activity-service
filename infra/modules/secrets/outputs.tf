output "github_webhook_secret_arn" {
  value = aws_secretsmanager_secret.github_webhook.arn
}
