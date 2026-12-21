variable "aws_region" {
  type    = string
  default = "us-east-2"
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name chosen for this account."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "Use a globally unique S3 bucket name with 3-63 lowercase letters, digits, dots, or hyphens."
  }
}
