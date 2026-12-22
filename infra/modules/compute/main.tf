locals {
  function_names = var.enable_database_bootstrap ? ["webhook", "metrics", "bootstrap"] : ["webhook", "metrics"]
  log_group_arns = {
    for function_name in local.function_names : function_name => "arn:${var.partition}:logs:${var.region}:${var.account_id}:log-group:/aws/lambda/${var.name}-${function_name}:*"
  }
  database_functions = {
    webhook = var.database_iam_user_arns.webhook
    metrics = var.database_iam_user_arns.metrics
  }
}

module "iam" {
  source = "../iam"

  name                      = var.name
  region                    = var.region
  partition                 = var.partition
  account_id                = var.account_id
  function_names            = local.function_names
  log_group_arns            = local.log_group_arns
  database_iam_user_arns    = local.database_functions
  webhook_secret_arn        = var.webhook_secret_arn
  master_secret_arn         = var.master_secret_arn
  kms_key_arn               = var.kms_key_arn
  enable_database_bootstrap = var.enable_database_bootstrap
  tags                      = var.tags
}

module "lambda" {
  source = "./lambda"

  name                      = var.name
  artifact_bucket           = var.artifact_bucket
  webhook_zip_path          = var.webhook_zip_path
  metrics_zip_path          = var.metrics_zip_path
  bootstrap_zip_path        = var.bootstrap_zip_path
  enable_database_bootstrap = var.enable_database_bootstrap
  webhook_secret_arn        = var.webhook_secret_arn
  master_secret_arn         = var.master_secret_arn
  private_subnet_ids        = var.private_subnet_ids
  lambda_security_group_id  = var.lambda_security_group_id
  database_host             = var.database_host
  database_port             = var.database_port
  database_name             = var.database_name
  database_usernames        = var.database_usernames
  role_arns                 = module.iam.role_arns
  log_retention_days        = var.log_retention_days
  memory_size               = var.memory_size
  timeout_seconds           = var.timeout_seconds
  bootstrap_timeout_seconds = var.bootstrap_timeout_seconds
  reserved_concurrency      = var.reserved_concurrency
  tags                      = var.tags
}

output "webhook_function_name" { value = module.lambda.webhook_function_name }
output "metrics_function_name" { value = module.lambda.metrics_function_name }
output "webhook_invoke_arn" { value = module.lambda.webhook_invoke_arn }
output "metrics_invoke_arn" { value = module.lambda.metrics_invoke_arn }
output "database_bootstrap_function_name" { value = module.lambda.database_bootstrap_function_name }
