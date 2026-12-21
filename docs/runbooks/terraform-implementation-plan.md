# Terraform Implementation Plan

## Task 1: Design and security baseline

- Acceptance: architecture, trust boundaries, secrets policy, costs, and open decisions are documented.
- Verification: review relative links and ensure no account-specific values or secret values are present.

## Task 2: Environment root and provider

- Acceptance: version constraints, region/name variables, tags, and development root are explicit; no remote backend is assumed.
- Verification: `terraform fmt -check -recursive` and `terraform validate` after provider initialization.

## Task 3: Network and database

- Acceptance: private subnets across two zones, restrictive security groups, encrypted PostgreSQL, TLS enforcement, and AWS-managed master credentials.
- Verification: inspect the plan for public addresses, ingress sources, encryption, deletion protection, snapshots, and estimated cost.

## Task 4: Secrets, IAM, logging, and artifact storage

- Acceptance: no plaintext secret values; separate Lambda roles; policies scoped to resource ARNs; bucket encryption, versioning, and public access blocks; bounded log retention.
- Verification: inspect generated IAM policy documents and bucket/database security settings.

## Task 5: Lambda packaging and API

- Acceptance: real Go Linux artifacts, scoped API Gateway invocation, JWT authorizer, throttling, request limits, and CORS limited to configured origins.
- Verification: local Go checks, artifact hash checks, Terraform plan review, and API authorization tests.

## Task 6: Audit, alarms, and cost guardrails

- Acceptance: actionable monitoring, audit configuration, budget alerts, and an operational cleanup runbook.
- Verification: confirm alarms and cost destinations are configured without placing secrets in code.

## Task 7: Pre-apply gate

- Acceptance: account identity, region, cost estimate, state backend, resource changes, and cleanup plan are reviewed with the user.
- Verification: run a reviewed `terraform plan`; no apply occurs until the user gives separate explicit authorization for the named AWS account and environment.

## Current status

Tasks 1-5 have an initial implementation. Go handlers use separate IAM database identities, and a one-time bootstrap function creates the restricted database roles and table. The AWS provider downloaded and `terraform validate` passed for the dev stack. The bootstrap root still needs provider initialization and validation. No AWS resources have been applied. Cost, account identity, region, Auth0 settings, alert email, and the final plan still require user review.
