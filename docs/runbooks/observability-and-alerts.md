# Observability and Alerting Lab

This lab teaches the difference between application logs, CloudWatch metrics and alarms, SNS delivery, and CloudTrail audit records. Terraform defines the resources; the operator reviews them in the AWS console after applying a reviewed plan.

## Alert flow

```text
Go Lambda (log/slog JSON) ──> CloudWatch Logs ──> metric filter ──> CloudWatch alarm ──> SNS email
AWS control-plane API calls ──> CloudTrail ──> S3 audit bucket and CloudWatch Logs ──> AccessDenied metric/alarm ──> SNS email
AWS service metrics (Lambda/API Gateway) ──> CloudWatch alarm ──> SNS email
```

Go does not send email or call SNS directly. It writes structured events with the standard library `log/slog`; CloudWatch converts selected event names to metrics and evaluates the alarms. Logs must not include secret values, authorization headers, full webhook payloads, or database credentials.

## What Terraform defines

| Signal | Source | Condition | Action |
| --- | --- | --- | --- |
| Webhook Lambda runtime errors | `AWS/Lambda` metric `Errors` | At least one error in a one-minute period | SNS email |
| Metrics Lambda runtime errors | `AWS/Lambda` metric `Errors` | At least one error in a one-minute period | SNS email |
| API Gateway server errors | `AWS/ApiGateway` metric `5xx` | At least one response in a one-minute period | SNS email |
| Invalid webhook signatures | Go `webhook_signature_rejected` JSON log event | Five events in five minutes | SNS email |
| Unrecognized webhook User-Agent | Go `webhook_user_agent_rejected` JSON log event | Ten events in five minutes | SNS email |
| Webhook processing failures | Go `webhook_processing_failed` JSON log event | One event in five minutes | SNS email |
| Metrics database failures | Go `metrics_request_failed` JSON log event | One event in five minutes | SNS email |
| AWS API access denied | CloudTrail log event with `errorCode` containing `AccessDenied` | One event in five minutes | SNS email |
| Monthly cost thresholds | AWS Budgets | 80% actual or 100% forecasted | Email directly from AWS Budgets |

CloudWatch alarm notifications use a restricted SNS topic policy. The email subscription is pending until the recipient confirms it. AWS Budgets notifications are configured separately and do not use this SNS topic. A budget is an alert, not a spending cap.

## Lab sequence

### 1. Before deployment

1. Confirm the intended AWS account and `us-east-2` region.
2. Confirm the cost alert email subscription plan and monthly budget amount in the ignored local `terraform.tfvars`.
3. Confirm the Terraform plan includes the CloudWatch log groups, metric filters, alarms, trail, SNS topic and subscription.
4. Review expected ongoing charges, especially RDS, interface endpoints, KMS, CloudTrail storage, logs and notifications.
5. Apply only after the complete plan and cleanup path are understood. Follow `terraform-apply-review.md`.

### 2. Confirm delivery channel

1. Open **Amazon SNS → Topics** and select the project's `security-alerts` topic.
2. Open **Subscriptions** and check that the email status is confirmed. Confirm the AWS subscription email.
3. Open **CloudWatch → Alarms → All alarms** and inspect the alarm list and each alarm's metric, threshold, period and SNS action.
4. If an alarm stays in `INSUFFICIENT_DATA`, check that the relevant service has emitted a metric or matching log event; missing data is configured as not breaching.

### 3. Follow an application signal from Go to SNS

1. In **CloudWatch → Log groups**, open `/aws/lambda/secure-github-activity-dev-webhook` and inspect a normal structured JSON event. Confirm it contains only service/event/request metadata and no secret or payload.
2. Open **Metric filters** for that log group. Confirm the `webhook_signature_rejected` filter publishes the application metric.
3. Send five deliberately invalid-signature requests to the dev webhook endpoint. This invokes the real Lambda and can send a real email alert. Run only against this lab endpoint after the webhook secret has been set.

From `infra/environments/dev`, obtain the base URL and use PowerShell:

```powershell
$apiBaseUrl = terraform output -raw api_base_url
1..5 | ForEach-Object {
  $deliveryId = [guid]::NewGuid().ToString()
  curl.exe -sS -o NUL -w "%{http_code}`n" -X POST "$apiBaseUrl/webhooks/github" `
    -H "Content-Type: application/json" `
    -H "X-GitHub-Event: push" `
    -H "User-Agent: GitHub-Hookshot/lab" `
    -H "X-GitHub-Delivery: $deliveryId" `
    -H "X-Hub-Signature-256: sha256=invalid" `
    --data "{}"
}
```

Each request should return HTTP `401`. Inspect the CloudWatch log event, the custom metric, then the alarm transition and SNS email. The alarm needs the filter to ingest its five matching log events; allow a few minutes for evaluation and delivery. Do not use this against a production endpoint.

### 4. Test the alarm-to-SNS wiring separately

The screenshot's `set-alarm-state` technique is a manual notification-path test. It does not create the metric, exercise the Go handler, or prove that a log filter matches. It temporarily forces an existing alarm state and can send a real SNS email. CloudWatch recalculates the state on the next evaluation.

List the deployed alarms first:

```powershell
aws cloudwatch describe-alarms `
  --alarm-name-prefix secure-github-activity-dev `
  --query "MetricAlarms[].AlarmName" `
  --output table `
  --region us-east-2
```

After choosing an existing lab alarm and confirming the email recipient, test that one alarm only:

```powershell
aws cloudwatch set-alarm-state `
  --alarm-name "secure-github-activity-dev-webhook-signature-rejected" `
  --state-value ALARM `
  --state-reason "Manual SNS notification-path test" `
  --region us-east-2
```

Use the exact name returned by `describe-alarms` if the project prefix was customized. This requires `cloudwatch:SetAlarmState`. Check the alarm history and inbox. This test may send a real notification; do not mistake it for a real security event.

### 5. Review CloudTrail

1. Open **CloudTrail → Trails** and check the project trail is logging in the intended region and is multi-region.
2. Open **CloudWatch → Log groups** and inspect `/aws/cloudtrail/secure-github-activity-dev` for management API events.
3. Use **CloudTrail → Event history** to inspect an AWS API call, its actor, event name, region and result.
4. Observe the `AccessDeniedEvents` metric filter and alarm after a legitimate denied API call occurs. Do not change the broad account role or create a risky IAM denial just to manufacture this event.
5. Check the private versioned S3 audit bucket for delivered log objects. CloudTrail records AWS control-plane activity; it does not capture webhook payloads or application commits.

### 6. Review, record and clean up

Record for each alarm: source, filter or metric, threshold, evaluation period, SNS action, test result and whether the notification arrived. Investigate false positives before changing thresholds. Review cost and retention. For cleanup, disable the GitHub webhook first and follow the separate reviewed Terraform cleanup procedure; do not delete the state backend before the managed resources.

## Expected learning outcomes

- CloudWatch Logs stores and searches records; metric filters count selected records.
- CloudWatch alarms evaluate metrics over time and transition among `OK`, `ALARM` and `INSUFFICIENT_DATA`.
- SNS delivers a notification after an alarm action; subscription confirmation and topic policy are required.
- CloudTrail audits AWS API activity, while Go logs explain application-level outcomes.
- `set-alarm-state` tests alarm notification wiring only; an invalid-signature request tests the Go-to-log-to-metric-to-alarm path.
