# Platzi Secure Software Course Lab Map

This guide maps the public lesson outline for Platzi's Secure Software course to this repository. The public outline lists 30 lessons across secure development, DevSecOps, AWS architecture, application security, data controls, monitoring, and CORS. Use the course video for its demonstrations; this guide records how to reproduce the ideas in this repository without copying account-specific values.

## How to work through each checkpoint

For every checkpoint:

1. Watch the matching lesson(s) and note the security question they answer.
2. Find the related code or Terraform resource in this repository.
3. Run only the local formatting/build/validation command listed for the current stage.
4. Before an AWS apply, inspect the account, region, full plan, costs, permissions and cleanup procedure.
5. Apply only the reviewed plan, then compare the AWS console with the code.
6. Record what was created, how it is protected, and how the next layer depends on it.

This repository uses two Terraform roots: `infra/bootstrap-state` and `infra/environments/dev`. `infra/` is a module container, not a Terraform root, so do not run `terraform init` from `infra/` itself. The dev root is a complete stack: a normal apply creates all enabled resources in dependency order, not only one module. Do not use `-target` as a substitute for staged roots.

## Course checkpoints

| Course lessons | Topic | Repository mapping and practice checkpoint |
| --- | --- | --- |
| 1–3 | Secure development, common risks, AAA/IAM | Read `docs/security/practices.md` and `docs/security/threat-model.md`. Explain authentication, authorization and auditing for the webhook, metrics route and AWS roles. |
| 4–6 | Go webhook, SQL injection, mocks | Review `cmd/webhook`, `internal/webhook` and `internal/database`. The database write uses parameters and the delivery ID for idempotency. Run local Go checks before cloud deployment. |
| 7–10 | DevSecOps, GitHub Actions, mocks, AWS budget | Inspect `.github/workflows/ci.yml`; it runs code and Terraform validation, not deployment. Configure the local budget inputs and understand that AWS Budgets sends notices but does not stop spend. |
| 11–14 | AWS architecture, CLI, IAM modules and root wiring | Confirm identity/region, then follow the Terraform state and plan steps below. This project composes network, database, secrets, compute and API modules. IAM policies are declared alongside the compute roles rather than in separate `policies` and `roles` modules; follow the role-to-policy references and outputs in `infra/modules/compute` and `infra/environments/dev`. |
| 15 | S3 for Lambda artifacts | Inspect the private, encrypted, versioned artifacts bucket in `infra/environments/dev`; build packages locally and check the plan's object uploads. |
| 16–17 | RDS, VPC and Lambda networking | Trace the module outputs from VPC/subnets/security groups into the private RDS subnet group and Lambda `vpc_config`. Verify there is no public database ingress. |
| 18 | API Gateway and Lambda | Inspect HTTP API routes, scoped Lambda invoke permissions, throttling and access logs in `infra/modules/api`. |
| 19–20 | Auth0 and JWT authorizer | Configure issuer and audience as non-secret local Terraform variables. This project uses API Gateway's native JWT authorizer for metrics instead of adding a custom authorizer Lambda, reducing application code while enforcing JWT validation at the API boundary. |
| 21–22 | Database secrets and private Lambda access | RDS manages the master credential in Secrets Manager; application Lambdas use IAM database authentication. The one-time bootstrap Lambda reads the managed master secret. The webhook secret is a separate Secrets Manager value. Interface VPC endpoints let private Lambdas reach Secrets Manager and CloudWatch Logs without a NAT Gateway. |
| 23–24 | Webhook sender check and HMAC integrity | The webhook checks GitHub's `User-Agent` prefix and `X-GitHub-Event`, then validates `X-Hub-Signature-256` over the raw body. User-Agent can be spoofed; HMAC verification is the integrity/authenticity control. |
| 25–26 | RDS TLS and KMS encryption | Inspect `rds.force_ssl`, client `sslmode=verify-full`, RDS storage encryption, the customer-managed KMS key and key rotation. |
| 27–29 | Go logging, CloudWatch/CloudTrail, SNS alerts | Use `docs/runbooks/observability-and-alerts.md` to follow `log/slog` JSON events into metric filters, alarms and SNS. Separately inspect CloudTrail management events and the AccessDenied alarm. |
| 30 | API Gateway CORS | CORS is disabled with an empty allowlist by default. If a browser client is added, configure explicit HTTPS origins (or localhost for local development); wildcard origins are rejected. |

## Terraform command sequence

Run commands from the stated repository directory. Fill ignored local templates with your own values; never put credentials or application secrets in them.

### A. Confirm AWS access and format the code

From the repository root:

```powershell
aws sts get-caller-identity
aws configure get region
terraform version
terraform fmt -recursive infra
```

Compare the AWS identity and selected region with the learning account. Stop if the account is not the intended one. The configuration defaults to `us-east-2`; set the chosen region consistently in the local templates.

### B. Bootstrap the Terraform state bucket

From the repository root:

```powershell
Set-Location infra/bootstrap-state
Copy-Item terraform.tfvars.example terraform.tfvars
terraform init -backend=false
terraform validate
terraform plan -out=bootstrap.tfplan
terraform show bootstrap.tfplan
```

The plan should create the protected state bucket and its settings. Review the globally unique bucket name, account, region and permissions. Applying this plan creates a real S3 resource. The bootstrap root keeps its own state locally; the new bucket is configured as the remote backend for the separate dev root.

### C. Configure and inspect the dev plan

Copy `infra/environments/dev/backend.example.hcl` and `terraform.tfvars.example` to ignored local files. Fill the state bucket, region, Auth0 issuer/audience, budget amount and alert email. Do not place passwords, AWS access keys or webhook values there.

From `infra/environments/dev`, build the Linux/ARM64 packages, initialize the remote backend, validate, and review the plan:

```powershell
Set-Location ..\..\..
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build-lambdas.ps1
Set-Location infra/environments/dev
terraform init -backend-config=backend.hcl
terraform validate
terraform plan -var-file=terraform.tfvars -out=dev.tfplan
terraform show dev.tfplan
```

Explain the module relationships and every IAM action in the plan before applying. Because this root is a full stack, the normal apply includes the VPC, endpoints, RDS, Lambda, API, logging/audit and alerting resources that are enabled.

### D. Apply and verify IAM/module references

Only after the entire plan and expected charges are approved, apply it yourself or request a separate explicit authorization for an agent to apply it. Then in the AWS console inspect:

1. VPC → subnets, route tables, security groups, interface endpoints and flow logs.
2. IAM → each Lambda execution role, trust policy and attached/inline permissions. Verify resource ARNs resolve to this deployment and each function has its own scope.
3. RDS and Secrets Manager → private/encrypted database, managed master secret and empty webhook secret container.
4. Lambda and API Gateway → runtime, VPC config, routes, invocation permissions and JWT authorizer.
5. CloudWatch, CloudTrail and SNS → log groups, metric filters, alarm actions, trail delivery and confirmed email subscription.

Use Terraform outputs to locate resources. Outputs include the webhook secret ARN, never its value. Enter the webhook secret value in Secrets Manager and GitHub webhook settings using the separate guide. Run the one-time database bootstrap, then set `enable_database_bootstrap = false`, review another plan and apply it to remove the privileged bootstrap function and role.

## Differences to learn rather than hide

- The course excerpt initializes and plans from a single `infra` root with separate IAM modules. This repository uses explicit state and dev roots plus reusable service modules. The Terraform concepts (`source`, inputs, outputs, ARN references, plan) are the same, but the commands and file paths differ.
- IAM role and policy resources are currently inside the compute module rather than two standalone modules. This lets you trace each function role and its exact policies together; we can split IAM modules later as a dedicated exercise.
- The metrics route uses the native API Gateway JWT authorizer, not an Auth0 authorizer Lambda.
- App Lambdas authenticate to PostgreSQL with IAM DB authentication; the RDS master credential remains managed by RDS and is used only by the temporary bootstrap function.
- CloudWatch/SNS and the CloudTrail alert path are defined as code and practiced in the linked observability runbook.

## Completion record

For each checkpoint record: lesson watched, files/resources inspected, command and result, security property verified, console observation, cost note, and open question. Mark a cloud checkpoint complete only after the reviewed apply and console verification; local code and a successful plan are not evidence that AWS resources exist.
