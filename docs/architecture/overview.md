# Architecture Overview

## User problem

Repository owners need a small service to collect and query commit activity from repositories they control. The service must reject forged webhook requests and restrict access to its metrics.

## Initial flow

1. GitHub sends a push webhook over HTTPS to API Gateway.
2. The webhook Lambda validates `X-Hub-Signature-256` against the exact request body with HMAC-SHA256.
3. The handler validates the event, extracts required metadata, and persists it to PostgreSQL.
4. An authenticated metrics request reaches API Gateway, passes JWT authorization, and invokes the metrics Lambda.
5. Lambda functions retrieve secrets through Secrets Manager permissions scoped to the required secret ARNs.
6. Go handlers emit structured JSON events through the standard `log/slog` package. CloudWatch Logs stores application and VPC Flow Logs, metric filters turn selected application and CloudTrail events into metrics, and alarms notify through SNS. CloudTrail records multi-region AWS API activity in a private, versioned S3 bucket.

## Components and responsibilities

| Component | Responsibility | Security boundary |
| --- | --- | --- |
| API Gateway | HTTPS ingress and API routing | Request validation, route throttling, JWT authorization, and optional explicit-origin CORS |
| Webhook Lambda | Verify and process GitHub events | HMAC validation, input validation, least-privilege role |
| Metrics Lambda | Return selected activity metrics | JWT authorization and read-only data access |
| RDS PostgreSQL | Persist required commit metadata | Private subnets, security groups, TLS, KMS encryption, IAM database authentication |
| Secrets Manager | Store webhook secret and RDS-managed admin credentials | Customer-managed KMS key and resource-scoped IAM access |
| Database bootstrap Lambda | Create the application database roles and schema once | Temporary function with narrowly scoped administrator-secret access; remove after setup |
| Terraform | Declare infrastructure | Reviewed plans, remote state access controls |
| GitHub Actions | Run code checks | No long-lived AWS credentials in repository secrets |
| CloudWatch and SNS | Store/search logs, derive selected log metrics, evaluate alarms, and deliver notifications | Restricted SNS topic policy, bounded log retention, explicit thresholds, confirmed email subscription |
| CloudTrail | Audit AWS control-plane API calls | Multi-region trail, log validation, private versioned S3 destination, CloudWatch access-denied detection |

## Data minimization

Store repository identity, commit identifier, message, author identifier, and event time only when required by the product. Do not persist the complete webhook payload by default. Never log secrets, authorization headers, or unredacted payloads.

## First deployment boundary

The first AWS iteration should contain only the components needed for one development environment in one region. Add each resource after reviewing its purpose, permissions, network exposure, expected cost, and cleanup path. No production environment is defined yet.
