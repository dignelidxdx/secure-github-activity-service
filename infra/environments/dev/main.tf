locals {
  name = "${var.project_name}-${var.environment}"

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Purpose     = "Secure software learning project"
  }

  private_subnets = slice(var.private_subnet_cidrs, 0, 2)
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    2
  )
}

module "network" {
  source = "../../modules/network"

  name                    = local.name
  region                  = var.aws_region
  vpc_cidr                = var.vpc_cidr
  private_subnet_cidrs    = local.private_subnets
  availability_zones      = local.availability_zones
  flow_log_retention_days = var.lambda_log_retention_days
  tags                    = local.common_tags
}

module "database" {
  source = "../../modules/database"

  name                       = local.name
  kms_key_arn                = aws_kms_key.application_data.arn
  database_name              = var.database_name
  master_username            = var.master_username
  engine_version             = data.aws_rds_engine_version.postgres.version
  parameter_group_family     = data.aws_rds_engine_version.postgres.parameter_group_family
  instance_class             = var.database_instance_class
  allocated_storage_gb       = var.database_allocated_storage_gb
  backup_retention_days      = var.database_backup_retention_days
  deletion_protection        = var.database_deletion_protection
  multi_az                   = var.database_multi_az
  private_subnet_ids         = module.network.private_subnet_ids
  database_security_group_id = module.network.database_security_group_id
  tags                       = local.common_tags
}

module "secrets" {
  source = "../../modules/secrets"

  name                 = local.name
  kms_key_arn          = aws_kms_key.application_data.arn
  recovery_window_days = var.secret_recovery_window_days
  tags                 = local.common_tags
}

resource "aws_s3_bucket" "lambda_artifacts" {
  bucket_prefix = "${local.name}-artifacts-"
  force_destroy = false
  tags          = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "lambda_artifacts" {
  bucket                  = aws_s3_bucket.lambda_artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "lambda_artifacts" {
  bucket = aws_s3_bucket.lambda_artifacts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "lambda_artifacts" {
  bucket = aws_s3_bucket.lambda_artifacts.id
  versioning_configuration { status = "Enabled" }
}

data "aws_iam_policy_document" "artifact_bucket_tls" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.lambda_artifacts.arn, "${aws_s3_bucket.lambda_artifacts.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "artifact_tls" {
  bucket = aws_s3_bucket.lambda_artifacts.id
  policy = data.aws_iam_policy_document.artifact_bucket_tls.json
}

resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "/aws/cloudtrail/${local.name}"
  retention_in_days = var.cloudtrail_log_retention_days
  tags              = local.common_tags
}

resource "aws_s3_bucket" "cloudtrail" {
  bucket_prefix = "${local.name}-audit-"
  force_destroy = false
  tags          = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "cloudtrail" {
  bucket                  = aws_s3_bucket.cloudtrail.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  rule {
    id     = "expire-audit-logs"
    status = "Enabled"
    filter { prefix = "" }
    expiration { days = var.cloudtrail_log_retention_days }
    noncurrent_version_expiration { noncurrent_days = var.cloudtrail_log_retention_days }
  }
}

data "aws_iam_policy_document" "cloudtrail_bucket" {
  statement {
    sid       = "AWSCloudTrailAclCheck"
    effect    = "Allow"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.cloudtrail.arn]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }

  statement {
    sid       = "AWSCloudTrailWrite"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.cloudtrail.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = ["arn:${data.aws_partition.current.partition}:cloudtrail:${var.aws_region}:${data.aws_caller_identity.current.account_id}:trail/${local.name}"]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.cloudtrail.arn, "${aws_s3_bucket.cloudtrail.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_versioning" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  versioning_configuration { status = "Enabled" }
}

data "aws_partition" "current" {}
data "aws_caller_identity" "current" {}

locals {
  database_iam_user_arns = {
    webhook = "arn:${data.aws_partition.current.partition}:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${module.database.resource_id}/activity_webhook"
    metrics = "arn:${data.aws_partition.current.partition}:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${module.database.resource_id}/activity_metrics"
  }
  lambda_package_paths = {
    webhook   = abspath("${path.root}/${var.lambda_package_paths.webhook}")
    metrics   = abspath("${path.root}/${var.lambda_package_paths.metrics}")
    bootstrap = abspath("${path.root}/${var.lambda_package_paths.bootstrap}")
  }
}

module "compute" {
  source = "../../modules/compute"

  region                    = var.aws_region
  partition                 = data.aws_partition.current.partition
  account_id                = data.aws_caller_identity.current.account_id
  name                      = local.name
  artifact_bucket           = aws_s3_bucket.lambda_artifacts.id
  webhook_zip_path          = local.lambda_package_paths.webhook
  metrics_zip_path          = local.lambda_package_paths.metrics
  bootstrap_zip_path        = local.lambda_package_paths.bootstrap
  enable_database_bootstrap = var.enable_database_bootstrap
  webhook_secret_arn        = module.secrets.github_webhook_secret_arn
  master_secret_arn         = module.database.master_secret_arn
  kms_key_arn               = aws_kms_key.application_data.arn
  private_subnet_ids        = module.network.private_subnet_ids
  lambda_security_group_id  = module.network.lambda_security_group_id
  database_host             = module.database.address
  database_port             = module.database.port
  database_name             = var.database_name
  database_usernames        = { webhook = "activity_webhook", metrics = "activity_metrics" }
  database_iam_user_arns    = local.database_iam_user_arns
  log_retention_days        = var.lambda_log_retention_days
  memory_size               = 256
  timeout_seconds           = 25
  bootstrap_timeout_seconds = 60
  reserved_concurrency      = var.lambda_reserved_concurrency
  tags                      = local.common_tags
}

module "api" {
  source = "../../modules/api"

  name                  = local.name
  jwt_issuer            = var.auth0_issuer
  jwt_audience          = var.auth0_audience
  cors_allowed_origins  = var.cors_allowed_origins
  webhook_invoke_arn    = module.compute.webhook_invoke_arn
  metrics_invoke_arn    = module.compute.metrics_invoke_arn
  webhook_function_name = module.compute.webhook_function_name
  metrics_function_name = module.compute.metrics_function_name
  log_retention_days    = var.lambda_log_retention_days
  throttle_burst_limit  = var.api_throttle_burst_limit
  throttle_rate_limit   = var.api_throttle_rate_limit
  tags                  = local.common_tags
}

resource "aws_s3_bucket_policy" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  policy = data.aws_iam_policy_document.cloudtrail_bucket.json
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch" {
  name = "${local.name}-cloudtrail-logs"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.common_tags
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch" {
  role = aws_iam_role.cloudtrail_to_cloudwatch.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
    }]
  })
}

resource "aws_cloudtrail" "this" {
  name                          = local.name
  s3_bucket_name                = aws_s3_bucket.cloudtrail.id
  cloud_watch_logs_group_arn    = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn     = aws_iam_role.cloudtrail_to_cloudwatch.arn
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  depends_on = [
    aws_s3_bucket_policy.cloudtrail,
    aws_iam_role_policy.cloudtrail_to_cloudwatch
  ]
  tags = local.common_tags
}

resource "aws_budgets_budget" "monthly" {
  name         = "${local.name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_amount)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_alert_email]
  }
}
