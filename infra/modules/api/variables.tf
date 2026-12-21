variable "name" { type = string }
variable "jwt_issuer" { type = string }
variable "jwt_audience" { type = string }
variable "cors_allowed_origins" {
  type    = list(string)
  default = []
  validation {
    condition = alltrue([
      for origin in var.cors_allowed_origins :
      !strcontains(origin, "*") && (startswith(origin, "https://") || startswith(origin, "http://localhost"))
    ])
    error_message = "CORS origins must be explicit HTTPS origins or localhost development origins; wildcards are not allowed."
  }
}
variable "webhook_invoke_arn" { type = string }
variable "metrics_invoke_arn" { type = string }
variable "webhook_function_name" { type = string }
variable "metrics_function_name" { type = string }
variable "log_retention_days" { type = number }
variable "throttle_burst_limit" { type = number }
variable "throttle_rate_limit" { type = number }
variable "tags" { type = map(string) }
