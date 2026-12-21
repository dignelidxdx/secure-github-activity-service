variable "aws_region" {
  description = "AWS region for the development environment."
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Lowercase project prefix used in AWS resource names."
  type        = string
  default     = "secure-github-activity"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,30}$", var.project_name))
    error_message = "Use 3-31 lowercase letters, digits, or hyphens; start with a letter."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev"], var.environment)
    error_message = "Only the dev environment is defined in this stack."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.40.1.0/24", "10.40.2.0/24"]
}

variable "database_name" {
  type    = string
  default = "activity"
}

variable "master_username" {
  description = "Non-secret RDS administrator username. The password is generated and managed by RDS."
  type        = string
  default     = "activity_admin"
}

variable "database_instance_class" {
  description = "RDS instance class. Check regional availability and pricing before applying."
  type        = string
  default     = "db.t3.micro"
}

variable "database_allocated_storage_gb" {
  type    = number
  default = 20
  validation {
    condition     = var.database_allocated_storage_gb >= 20
    error_message = "PostgreSQL RDS storage must be at least 20 GiB."
  }
}

variable "database_backup_retention_days" {
  type    = number
  default = 7
  validation {
    condition     = var.database_backup_retention_days >= 1 && var.database_backup_retention_days <= 35
    error_message = "Choose a backup retention period from 1 to 35 days."
  }
}

variable "database_deletion_protection" {
  description = "Keep enabled to prevent accidental deletion; disable only after reviewing cleanup and snapshots."
  type        = bool
  default     = true
}

variable "database_multi_az" {
  description = "Multi-AZ improves availability but increases cost; disabled for the dev learning environment."
  type        = bool
  default     = false
}

variable "secret_recovery_window_days" {
  type    = number
  default = 7
  validation {
    condition     = var.secret_recovery_window_days >= 7 && var.secret_recovery_window_days <= 30
    error_message = "Secrets Manager recovery window must be between 7 and 30 days."
  }
}

variable "lambda_package_paths" {
  description = "Paths to prebuilt Linux/arm64 Lambda zip packages, relative to the dev environment root."
  type        = map(string)
  default = {
    webhook   = "../../../dist/webhook.zip"
    metrics   = "../../../dist/metrics.zip"
    bootstrap = "../../../dist/database-bootstrap.zip"
  }
}

variable "enable_database_bootstrap" {
  description = "Deploy the privileged, one-time DB bootstrap Lambda. Set false and apply again after it has run successfully."
  type        = bool
  default     = true
}

variable "lambda_log_retention_days" {
  type    = number
  default = 30
}

variable "api_throttle_burst_limit" {
  description = "HTTP API burst request limit; tune to expected personal use."
  type        = number
  default     = 10
}

variable "api_throttle_rate_limit" {
  description = "HTTP API steady-state requests per second; tune to expected personal use."
  type        = number
  default     = 5
}

variable "lambda_reserved_concurrency" {
  type    = number
  default = 5
}

variable "cloudtrail_log_retention_days" {
  description = "Retention for CloudTrail objects in the audit bucket. Choose according to your learning and retention needs."
  type        = number
  default     = 90
  validation {
    condition     = contains([30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.cloudtrail_log_retention_days)
    error_message = "Use a CloudWatch-supported retention period in days."
  }
}

variable "monthly_budget_amount" {
  description = "Monthly USD budget used to send cost threshold notifications; set for your intended practice spend."
  type        = number
  validation {
    condition     = var.monthly_budget_amount > 0
    error_message = "Monthly budget must be greater than zero USD."
  }
}

variable "budget_alert_email" {
  description = "Email address that receives AWS Budget threshold notifications."
  type        = string
  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_alert_email))
    error_message = "Enter a valid alert email address in your untracked tfvars file."
  }
}

variable "auth0_issuer" {
  description = "Auth0 JWT issuer URL, including trailing slash, for the metrics API."
  type        = string
  validation {
    condition     = startswith(var.auth0_issuer, "https://") && endswith(var.auth0_issuer, "/")
    error_message = "Auth0 issuer must be an HTTPS URL ending in a slash."
  }
}

variable "auth0_audience" {
  description = "Auth0 API audience accepted by the metrics API."
  type        = string
  validation {
    condition     = length(trimspace(var.auth0_audience)) > 0
    error_message = "Auth0 audience must not be empty."
  }
}

variable "cors_allowed_origins" {
  description = "Explicit browser origins allowed to call the metrics API. Keep empty for server-to-server use."
  type        = list(string)
  default     = []
  validation {
    condition = alltrue([
      for origin in var.cors_allowed_origins :
      !strcontains(origin, "*") && (startswith(origin, "https://") || startswith(origin, "http://localhost"))
    ])
    error_message = "CORS origins must be explicit HTTPS origins or localhost development origins; wildcards are not allowed."
  }
}
