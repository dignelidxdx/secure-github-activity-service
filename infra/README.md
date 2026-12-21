# Terraform Infrastructure

Terraform is organized into reusable modules and an environment root under `environments/dev`. The dev root describes a complete learning stack; running a normal apply creates all enabled resources, not only the VPC. Use Terraform to create and change resources, then the AWS console to inspect them. Do not use `-target` as a routine way to apply one layer.

The `bootstrap-state` configuration creates a private, encrypted, versioned S3 bucket for the later environment state. Its initial state is local, so keep that local state file secure until the environment backend is initialized and state is migrated. The dev root uses a partial S3 backend; copy `environments/dev/backend.example.hcl` to the ignored `environments/dev/backend.hcl`, set the bucket created by the bootstrap step, then initialize with `-backend-config=backend.hcl -migrate-state`. Restrict state bucket read/write access to the operator role; Terraform state can include sensitive metadata.

Follow the complete [Terraform review and apply runbook](../docs/runbooks/terraform-apply-review.md) before creating AWS resources. It lists the dependency order and console checks for each service.

Keep backend configuration, variable values, state, and plans out of Git. Review every plan, identity policy, network path, and cost before applying it. Do not use credentials or resource identifiers copied from another account or project. RDS, VPC interface endpoints, CloudTrail storage, and other AWS resources are billable.

The dev stack expects prebuilt Linux/arm64 Go Lambda packages in `dist/`; build them with `scripts/build-lambdas.ps1` from PowerShell at the repository root. The one-time database bootstrap Lambda creates the restricted application roles, and should then be removed through a reviewed Terraform plan. The budget covers the AWS account's total spend, not just this project; use an isolated learning account or account for existing spend when setting the threshold. The Auth0 issuer/audience, alert email, budget amount, AWS account, and region must be reviewed before planning.
