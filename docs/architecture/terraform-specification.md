# Terraform Infrastructure Specification

## Purpose

Provision one development environment for the GitHub activity service, with security controls visible and reviewable as Terraform. The reference project supplies the learning scenario and service choices; its account identifiers, resource names, network IDs, and credential values are not portable and must not be reused.

## Scope

The development stack is planned to include:

- One regional VPC with private application and database subnets across two Availability Zones.
- No public database address and no inbound database rule from the internet.
- A PostgreSQL RDS instance with encryption, TLS enforcement, deletion protection configurable for development, and an AWS-managed master password in Secrets Manager.
- A dedicated webhook secret container whose value is entered through a separate secure operator step, never as a Terraform variable or state value.
- Separate least-privilege Lambda execution roles, encrypted artifact storage with public access blocked, and scoped log permissions.
- API Gateway HTTPS routes, Lambda invoke permissions scoped to the API, and a JWT authorizer configured with Auth0 issuer and audience values.
- Optional API CORS that stays disabled unless explicit HTTPS or localhost origins are supplied; wildcard origins are rejected.
- CloudWatch log retention and a CloudTrail plan for account audit events.
- Terraform variables for non-secret choices such as region, naming prefix, Auth0 issuer/audience, and the operator's alert destination.

## Security requirements

1. No credentials, account IDs, subnet IDs, or existing resource ARNs are copied from the reference project.
2. No plaintext passwords or webhook secret values are declared in Terraform. RDS creates and manages its master password; the webhook secret is entered after infrastructure creation through an approved secure channel.
3. Terraform state is treated as sensitive. The development backend is configured separately after an encrypted, versioned, access-restricted state bucket exists. No backend bucket name is assumed or reused.
4. RDS accepts traffic only from the application security group and uses private subnets.
5. Lambda roles are separate and scoped to the exact secret, log group, and network actions required.
6. CloudWatch log retention is bounded; payloads and secrets are not logged.
7. Cost controls and a destruction procedure are documented. RDS, NAT gateways, VPC endpoints, and CloudTrail storage can incur charges.

## Design choices and trade-offs

- Private Lambda-to-RDS connectivity is included to demonstrate VPC security. To avoid an always-on NAT Gateway, the environment should use narrowly scoped VPC endpoints for AWS APIs that the functions need. This reduces one cost source but interface endpoints still incur charges.
- RDS is included because persistence is part of the course scenario. It is a billable resource and must be applied only after reviewing the account, region, instance size, backup retention, and expected practice duration.
- A remote Terraform backend is not hard-coded. Bootstrapping state storage and configuring its backend are separate, reviewed steps to avoid overwriting or sharing an existing state file.
- The reference uses Auth0. The API accepts issuer and audience as non-secret configuration; Auth0 tenant setup remains operator-owned.

## Readiness boundary

Terraform expects the real Go webhook, metrics, and one-time database-bootstrap packages in the ignored `dist/` directory. Build them with `scripts/build-lambdas.ps1`; the compute module checks that the required package files exist before it can apply. The bootstrap function has no public API route and should be removed after it creates the two restricted database roles.

## Open decisions before applying

- AWS account and region to use (the source project region is only a suggested starting point).
- Auth0 issuer and API audience.
- Cost alert email and budget threshold.
- RDS class, backup retention, and whether deletion protection should be enabled during the practice.
- How and when the actual webhook secret will be entered securely.
- Whether to enable CloudTrail as an organization trail or an account trail, and its retention/storage cost.
