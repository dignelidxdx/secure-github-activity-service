# Threat Model

## Assets

- GitHub webhook secret and database credentials.
- Commit metadata and repository identifiers.
- AWS account resources, Terraform state, and deployment identity.
- Metrics API access tokens.

## Trust boundaries

- GitHub to API Gateway (public HTTPS ingress).
- API Gateway to Lambda (AWS service invocation).
- Lambda to Secrets Manager and RDS (IAM and VPC boundaries).
- Metrics clients to the authenticated API.
- GitHub Actions to AWS (deployment identity boundary, introduced later).

## Threats and controls

| Threat | Initial controls | Verification exercise |
| --- | --- | --- |
| Forged or modified webhook | HMAC-SHA256 over the raw request body; constant-time comparison | Alter one body byte or signature and expect rejection |
| Replay or duplicate delivery | Persist GitHub delivery ID and enforce idempotency | Submit the same delivery twice and verify one logical record |
| Malformed or oversized input | Content type, request size, schema, and required-field validation | Test invalid JSON, missing fields, and oversized body |
| SQL injection | Parameterized SQL and bounded inputs | Submit SQL metacharacters and verify they remain data |
| Secret exposure | Secrets Manager, narrow IAM, redacted logs | Inspect logs and role policies for secret leakage or broad access |
| Unauthorized metrics access | JWT authorizer and route-level access control | Test missing, invalid, expired, and valid tokens |
| Public database exposure | Private subnet placement and restrictive security groups | Inspect Terraform plan and network rules |
| Cost or resource sprawl | Budget alarms, tags, one dev environment, documented teardown | Review active resources and cleanup checklist |

## Assumptions and limitations

The initial service processes repositories explicitly configured by its owner. It is not a multi-tenant SaaS product. Rate limits, retention policy, secret rotation, and production availability targets remain design decisions to revisit before broader use.
