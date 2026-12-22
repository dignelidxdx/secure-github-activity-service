# AWS Practice Sequence

This sequence is for a development environment in an AWS account you control. It does not deploy anything automatically.

## Before creating resources

1. Select one AWS region and confirm the account identity locally.
2. Configure an AWS budget and cost notifications.
3. Decide a unique project prefix and resource tags.
4. Choose a Terraform state backend with restricted access, encryption, and versioning. Bootstrap that backend as a separately reviewed step.
5. Use a dedicated role and short-lived credentials. Do not commit credentials or state.

## Incremental milestones

1. **Local application:** implement and test event parsing, HMAC verification, and idempotency without AWS.
2. **CI checks:** run Go tests, `go vet`, formatting checks, and reviewed security scanners in GitHub Actions.
3. **Identity and state:** configure local Terraform, backend access, and least-privilege deployment identity; inspect state security.
4. **Storage and IAM:** create only the artifact bucket and scoped Lambda roles. Review encryption, public access blocks, and IAM actions.
5. **Webhook endpoint:** deploy API Gateway and webhook Lambda. Add the webhook secret in Secrets Manager through a secure operator workflow.
6. **Database:** provision private networking and a small PostgreSQL RDS instance with encryption and TLS. Restrict ingress to the Lambda security group.
7. **Metrics authorization:** add the metrics Lambda and JWT authorizer; verify denied and permitted requests.
8. **Audit and alerts:** follow [Observability and Alerting Lab](observability-and-alerts.md) to trace `slog` JSON events and CloudTrail records through CloudWatch metric filters, alarms, and SNS email.
9. **Cleanup practice:** disable the GitHub webhook, back up anything needed, inspect dependencies, run a reviewed destroy, and confirm billable resources are removed.

## Gate for each milestone

Before applying infrastructure, inspect `terraform fmt -check`, `terraform validate`, and `terraform plan`; explain each resource and permission; estimate its cost; and confirm the cleanup path. Never apply a plan you do not understand. Production deployment, remote publication, or permission changes require separate explicit authorization.
