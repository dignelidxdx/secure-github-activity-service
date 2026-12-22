locals {
  functions = merge({
    webhook = { zip_path = var.webhook_zip_path, secret_arn = var.webhook_secret_arn }
    metrics = { zip_path = var.metrics_zip_path, secret_arn = "" }
    }, var.enable_database_bootstrap ? {
    bootstrap = { zip_path = var.bootstrap_zip_path, secret_arn = "" }
  } : {})
}

resource "aws_cloudwatch_log_group" "this" {
  for_each          = local.functions
  name              = "/aws/lambda/${var.name}-${each.key}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_s3_object" "package" {
  for_each = local.functions
  bucket   = var.artifact_bucket
  key      = "${var.name}/${each.key}.zip"
  source   = each.value.zip_path
  etag     = filemd5(each.value.zip_path)

  lifecycle {
    precondition {
      condition     = fileexists(each.value.zip_path)
      error_message = "Build the ${each.key} Lambda zip before applying Terraform. See the build runbook."
    }
  }
}

resource "aws_lambda_function" "this" {
  for_each                       = local.functions
  function_name                  = "${var.name}-${each.key}"
  role                           = var.role_arns[each.key]
  handler                        = "bootstrap"
  runtime                        = "provided.al2023"
  architectures                  = ["arm64"]
  s3_bucket                      = var.artifact_bucket
  s3_key                         = aws_s3_object.package[each.key].key
  source_code_hash               = filebase64sha256(each.value.zip_path)
  memory_size                    = var.memory_size
  timeout                        = each.key == "bootstrap" ? var.bootstrap_timeout_seconds : var.timeout_seconds
  reserved_concurrent_executions = var.reserved_concurrency

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }

  environment {
    variables = {
      DATABASE_HOST      = var.database_host
      DATABASE_PORT      = tostring(var.database_port)
      DATABASE_NAME      = var.database_name
      DATABASE_USER      = lookup(var.database_usernames, each.key, var.database_usernames.webhook)
      WEBHOOK_SECRET_ARN = each.value.secret_arn
      MASTER_SECRET_ARN  = each.key == "bootstrap" ? var.master_secret_arn : ""
      LOG_LEVEL          = "INFO"
    }
  }

  tags = var.tags
}

output "webhook_function_name" { value = aws_lambda_function.this["webhook"].function_name }
output "metrics_function_name" { value = aws_lambda_function.this["metrics"].function_name }
output "webhook_invoke_arn" { value = aws_lambda_function.this["webhook"].invoke_arn }
output "metrics_invoke_arn" { value = aws_lambda_function.this["metrics"].invoke_arn }
output "database_bootstrap_function_name" {
  value = try(aws_lambda_function.this["bootstrap"].function_name, null)
}
