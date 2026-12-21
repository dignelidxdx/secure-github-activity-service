locals {
  base_functions = {
    webhook = {
      zip_path   = var.webhook_zip_path
      secret_arn = var.webhook_secret_arn
    }
    metrics = {
      zip_path   = var.metrics_zip_path
      secret_arn = ""
    }
  }

  all_functions = merge(local.base_functions, {
    bootstrap = {
      zip_path   = var.bootstrap_zip_path
      secret_arn = ""
    }
  })

  functions = var.enable_database_bootstrap ? local.all_functions : local.base_functions

  database_functions = {
    for name, function in local.functions : name => function
    if contains(["webhook", "metrics"], name)
  }
}

resource "aws_cloudwatch_log_group" "lambda" {
  for_each          = local.all_functions
  name              = "/aws/lambda/${var.name}-${each.key}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  for_each           = local.functions
  name               = "${var.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = var.tags
}

resource "aws_iam_role_policy" "lambda_logs" {
  for_each = local.functions
  name     = "write-function-logs"
  role     = aws_iam_role.lambda[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "${aws_cloudwatch_log_group.lambda[each.key].arn}:*"
    }]
  })
}

resource "aws_iam_role_policy" "lambda_vpc" {
  for_each = local.functions
  name     = "manage-vpc-network-interfaces"
  role     = aws_iam_role.lambda[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeSubnets",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeNetworkInterfaces"]
        Resource = "*"
      },
      {
        Effect = "Deny"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeSubnets",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "lambda:SourceFunctionArn" = "arn:${var.partition}:lambda:${var.region}:${var.account_id}:function:${var.name}-${each.key}"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "lambda_database" {
  for_each = local.database_functions
  name     = "connect-to-application-database"
  role     = aws_iam_role.lambda[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["rds-db:connect"]
      Resource = var.database_iam_user_arns[each.key]
    }]
  })
}

resource "aws_iam_role_policy" "bootstrap_master_secret" {
  count = var.enable_database_bootstrap ? 1 : 0
  name  = "read-rds-managed-master-secret"
  role  = aws_iam_role.lambda["bootstrap"].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = var.master_secret_arn
      }, {
      Effect   = "Allow"
      Action   = ["kms:Decrypt"]
      Resource = var.kms_key_arn
      Condition = {
        StringEquals = {
          "kms:EncryptionContext:SecretARN" = var.master_secret_arn
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "webhook_secret" {
  name = "read-webhook-secret"
  role = aws_iam_role.lambda["webhook"].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = var.webhook_secret_arn
      }, {
      Effect   = "Allow"
      Action   = ["kms:Decrypt"]
      Resource = var.kms_key_arn
      Condition = {
        StringEquals = {
          "kms:EncryptionContext:SecretARN" = var.webhook_secret_arn
        }
      }
    }]
  })
}

resource "aws_s3_object" "lambda_package" {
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
  role                           = aws_iam_role.lambda[each.key].arn
  handler                        = "bootstrap"
  runtime                        = "provided.al2023"
  architectures                  = ["arm64"]
  s3_bucket                      = var.artifact_bucket
  s3_key                         = aws_s3_object.lambda_package[each.key].key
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

  tags       = var.tags
  depends_on = [aws_iam_role_policy.lambda_logs, aws_iam_role_policy.lambda_vpc, aws_iam_role_policy.bootstrap_master_secret]
}

output "webhook_function_name" { value = aws_lambda_function.this["webhook"].function_name }
output "metrics_function_name" { value = aws_lambda_function.this["metrics"].function_name }
output "webhook_invoke_arn" { value = aws_lambda_function.this["webhook"].invoke_arn }
output "metrics_invoke_arn" { value = aws_lambda_function.this["metrics"].invoke_arn }
output "database_bootstrap_function_name" {
  value = try(aws_lambda_function.this["bootstrap"].function_name, null)
}
