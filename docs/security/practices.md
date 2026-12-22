# Security Practices

- Keep the domain independent from AWS SDK, HTTP, and database implementations.
- Validate webhook signatures against the exact raw request body before parsing or acting on it.
- Compare MAC values with a constant-time comparison function.
- Reject missing, malformed, oversized, or unsupported requests at the HTTP boundary.
- Use parameterized SQL; never construct SQL from user-controlled strings.
- Store only required data and define a retention period before production use.
- Give each Lambda a separate IAM role with only required actions and resource ARNs.
- Use separate PostgreSQL IAM-authenticated roles for webhook writes and metrics reads; application Lambdas do not receive the RDS administrator secret.
- Keep the privileged database-bootstrap Lambda only for initialization, then remove its function and administrator-secret access.
- Scope KMS decrypt permissions to the intended secret ARN through the Secrets Manager encryption context.
- Keep RDS private and allow inbound traffic only from the application security group.
- Require TLS for database connections and encryption at rest for stored data.
- Keep secrets out of source, Git history, logs, workflow output, and Terraform state where possible.
- Use the Go standard-library `log/slog` JSON logger consistently. Keep stable event names for metric filters; log request IDs and failure categories, never credentials, authorization headers, or webhook bodies.
- Treat Go logging and alert delivery as separate layers: CloudWatch Logs stores events, metric filters derive counts, alarms evaluate thresholds, and SNS delivers notifications.
- Use short-lived GitHub Actions credentials through OIDC when deployment automation is introduced.
- Run unit tests and static analysis for every change; add dependency and Terraform security scans as their configuration is reviewed.
- Review `terraform plan`, expected costs, and rollback/cleanup steps before any apply.
