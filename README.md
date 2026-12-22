# Secure GitHub Activity Service

A security-focused service that receives GitHub repository webhooks, verifies their authenticity, stores necessary commit metadata, and exposes protected activity metrics on AWS.

## Goals

- Validate GitHub webhook deliveries with HMAC-SHA256 before processing them.
- Store only the commit metadata needed for the service's metrics.
- Expose metrics through an authenticated API.
- Apply least-privilege IAM, managed secrets, encrypted connections, and useful audit logs.
- Provision AWS infrastructure with Terraform and validate changes with GitHub Actions.
- Build and deploy incrementally, reviewing each infrastructure plan before applying it.

## Architecture and learning path

See [architecture overview](docs/architecture/overview.md), [security model](docs/security/threat-model.md), the [Terraform specification](docs/architecture/terraform-specification.md), the [AWS practice sequence](docs/runbooks/aws-practice-sequence.md), and the [Platzi course lab map](docs/runbooks/platzi-course-lab-map.md). The development stack uses API Gateway, Go Lambda functions, private PostgreSQL on RDS, Secrets Manager, IAM database authentication, KMS, CloudWatch, CloudTrail, and Terraform.

![AWS components and Terraform provisioning architecture](docs/architecture/aws-terraform-architecture.svg)

Open the [AWS and Terraform architecture diagram](docs/architecture/aws-terraform-architecture.svg) to view it separately.

## Repository layout

```text
cmd/                 Lambda entry points
common/              Shared HTTP and response helpers
internal/            Application behavior and domain boundaries
infra/               Terraform modules and dev environment
docs/                Architecture, security, and operational guides
.github/workflows/   Automated code checks
```

## Local development

Requires Go 1.26 or newer. Run focused checks from the repository root:

```sh
go test ./...
go vet ./...
```

Build Lambda packages for AWS from PowerShell with `make lambda-build`, or run `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build-lambdas.ps1` directly. The packages are written to ignored `dist/` artifacts.

AWS credentials are not needed for local unit tests or package builds. Do not place credentials, webhook secrets, Terraform state, or generated plans in Git. AWS deployment steps are documented separately and require an explicit review of cost, identity, region, and `terraform plan` before any apply. A temporary database-bootstrap Lambda reads the RDS-managed administrator secret to create separate, least-privilege IAM-authenticated database roles; remove that Lambda after it succeeds.

## Security

See [security practices](docs/security/practices.md) and [vulnerability reporting](SECURITY.md). Do not log secret values, authorization headers, or full webhook payloads. Report suspected vulnerabilities privately through GitHub's security advisory flow for this repository.

## Status

The service and Terraform development stack are implemented locally. AWS resources have not been deployed; use the course lab map and review runbooks to prepare, inspect and apply a plan deliberately.
