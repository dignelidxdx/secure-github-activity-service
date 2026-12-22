# Terraform AWS Review and Apply Runbook

This runbook creates real AWS resources and may incur ongoing charges. It is a review guide; do not apply a plan until you have confirmed the AWS account, region, budget, resources, and cleanup path.

## 1. Verify the AWS identity

Use a dedicated learning account or role with short-lived credentials. Confirm the active identity and region before Terraform:

```powershell
aws sts get-caller-identity
aws configure get region
```

Do not paste credentials, secret values, or the output of a Secrets Manager retrieval into chat or Git.

## 2. Create the Terraform state bucket

Choose a globally unique S3 bucket name and set your region in a local, ignored variables file:

```powershell
Set-Location infra/bootstrap-state
Copy-Item terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` locally. Then initialize without a remote backend, format, validate, and review the bootstrap plan:

```powershell
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform plan -out=bootstrap.tfplan
terraform show bootstrap.tfplan
```

After you have reviewed the bucket name, account, region, encryption, public access block, and expected costs, apply the reviewed plan:

```powershell
terraform apply bootstrap.tfplan
terraform output -raw state_bucket_name
```

The bootstrap state begins locally. Move it into its versioned S3 backend promptly, using the bucket name Terraform returned. Stay in `infra/bootstrap-state` for this command:

```powershell
terraform init -migrate-state `
  -backend-config="bucket=YOUR_STATE_BUCKET" `
  -backend-config="key=secure-github-activity/bootstrap/terraform.tfstate" `
  -backend-config="region=us-east-2" `
  -backend-config="encrypt=true" `
  -backend-config="use_lockfile=true"
```

## 3. Configure and review the full development stack

From the repository root, make local copies of the templates. These files are ignored by Git:

```powershell
Set-Location infra/environments/dev
Copy-Item backend.example.hcl backend.hcl
Copy-Item terraform.tfvars.example terraform.tfvars
```

Edit both files locally. Use the actual state bucket, your region, Auth0 issuer and audience, a budget amount that fits your practice, and an email you control. Never put a password or the GitHub webhook secret in either file. Return to the repository root and build Linux/arm64 Lambda zip artifacts before planning:

```powershell
Set-Location ..\..\..
make lambda-build
```

Return to `infra/environments/dev`, initialize, validate, and review the full plan:

```powershell
terraform init -backend-config=backend.hcl
terraform fmt -check -recursive ..\..
terraform validate
terraform plan -var-file=terraform.tfvars -out=dev.tfplan
terraform show dev.tfplan
```

Review every resource, IAM action, network rule, RDS class, retention period, SNS email subscription, CloudTrail setting, and estimated account-wide cost. Confirm the plan targets the intended AWS identity and region. Do not apply if Lambda packages or the restricted database role are not ready.

## 4. Apply once, then learn by inspecting dependency layers

The `dev` root is a single Terraform stack. A normal apply creates all enabled resources in dependency order; it does not stop after the VPC. Avoid `-target` as a learning workflow because it can leave partial state and unexpected dependencies. Applying contacts AWS and creates billable resources. A separate explicit authorization is required before an agent performs this action. If you choose to apply it yourself after reviewing the complete plan:

```powershell
terraform apply dev.tfplan
```

After Terraform completes, use the AWS console to inspect the resources in this order. For each, compare its configuration with the Terraform files and observe the security control before moving to the next layer. Follow [Observability and Alerting Lab](observability-and-alerts.md) for the CloudWatch, SNS, CloudTrail and Go alert exercises:

1. **VPC** — VPC console: check the VPC CIDR, two private subnets in separate Availability Zones, no Internet Gateway or NAT Gateway, and VPC Flow Logs.
2. **VPC endpoints and security groups** — check the Secrets Manager and CloudWatch Logs interface endpoints, endpoint private DNS, and that the Lambda security group can reach only PostgreSQL and HTTPS endpoints.
3. **KMS and Secrets Manager** — check the customer-managed key rotation setting and the RDS-managed master secret. The webhook secret container exists, but its value is intentionally not in Terraform.
4. **RDS** — check PostgreSQL is private, encrypted, has backups/deletion protection, and its security group accepts port 5432 only from the Lambda security group. Do not expose the DB publicly to connect from your laptop.
5. **IAM and Lambda** — compare each function's execution role. The bootstrap function is temporary and privileged; webhook and metrics have separate database identities and access.
6. **API Gateway and Auth0** — check HTTPS routes, the JWT authorizer on metrics, webhook route signature validation, throttling and access logs.
7. **CloudTrail, CloudWatch, SNS and Budgets** — check trail delivery, log retention, alarms, confirm the SNS email subscription, and review the account-wide budget alert.

Inspect Terraform outputs for endpoint and resource names. Outputs do not include password or webhook secret values. The RDS master password is generated and managed by RDS in Secrets Manager. Never copy it into Terraform, Git, or chat.

Then create the GitHub webhook secret version in Secrets Manager and configure the same value in the GitHub webhook settings yourself. Do not put either value in `terraform.tfvars`.

Get the one-time bootstrap function name and invoke it once in the Lambda console with an empty JSON event (`{}`). It creates two PostgreSQL roles: one can insert webhook rows, and one can read metrics. After the invocation succeeds, set `enable_database_bootstrap = false` in the local `terraform.tfvars`, review a new plan, and apply it to remove the privileged bootstrap function and role. Its bounded CloudWatch log group remains available for review. Then test the webhook and authenticated metrics route.

The SNS email subscription sends a confirmation message after apply; confirm it in the inbox you configured. A budget sends alerts but does not cap or stop AWS spending.

## 5. Cleanup

RDS deletion protection and final snapshots are enabled by default. Cleanup requires a separate reviewed plan, disabling deletion protection, and deciding what to do with the final snapshot, audit logs, and state bucket. Keep the Terraform state backend until all other resources are gone. The state bucket has `prevent_destroy` and should be retained unless you intentionally complete a separate state-retirement procedure.
