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

See [architecture overview](docs/architecture/overview.md), [security model](docs/security/threat-model.md), and the [AWS practice sequence](docs/runbooks/aws-practice-sequence.md). The initial architecture is deliberately small: API Gateway, Go Lambda functions, PostgreSQL on RDS, Secrets Manager, IAM, CloudWatch, CloudTrail, and Terraform.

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

Requires Go 1.22 or newer. Run focused checks from the repository root:

```sh
go test ./...
go vet ./...
```

AWS credentials are not needed for local unit tests. Do not place credentials, webhook secrets, Terraform state, or generated plans in Git. AWS deployment steps are documented separately and require an explicit review of cost, identity, region, and `terraform plan` before any apply.

## Security

See [security practices](docs/security/practices.md) and [vulnerability reporting](SECURITY.md). Do not log secret values, authorization headers, or full webhook payloads. Report suspected vulnerabilities privately through GitHub's security advisory flow for this repository.

## Status

The repository starts with the project skeleton and security design. AWS resources are not deployed by this repository setup.
