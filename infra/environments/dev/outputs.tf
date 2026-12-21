output "aws_region" { value = var.aws_region }
output "vpc_id" { value = module.network.vpc_id }
output "database_endpoint" { value = module.database.address }
output "database_port" { value = module.database.port }
output "database_master_secret_arn" {
  description = "ARN only; retrieve the secret value through the AWS console when authorized."
  value       = module.database.master_secret_arn
}
output "github_webhook_secret_arn" {
  description = "Secret container ARN; set the value separately through a secure workflow."
  value       = module.secrets.github_webhook_secret_arn
}
output "lambda_artifact_bucket" { value = aws_s3_bucket.lambda_artifacts.id }
output "cloudtrail_bucket" { value = aws_s3_bucket.cloudtrail.id }
output "monthly_budget_name" { value = aws_budgets_budget.monthly.name }
output "application_kms_key_arn" { value = aws_kms_key.application_data.arn }
output "api_base_url" { value = module.api.base_url }
output "webhook_lambda_name" { value = module.compute.webhook_function_name }
output "metrics_lambda_name" { value = module.compute.metrics_function_name }
output "database_bootstrap_lambda_name" { value = module.compute.database_bootstrap_function_name }
