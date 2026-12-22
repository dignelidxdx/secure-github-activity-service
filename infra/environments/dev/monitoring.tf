resource "aws_sns_topic" "security_alerts" {
  name = "${local.name}-security-alerts"
  tags = local.common_tags
}

data "aws_iam_policy_document" "security_alerts" {
  statement {
    sid       = "AllowCloudWatchAlarmsFromThisAccount"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.security_alerts.arn]

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${data.aws_partition.current.partition}:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${local.name}-*"]
    }
  }
}

resource "aws_sns_topic_policy" "security_alerts" {
  arn    = aws_sns_topic.security_alerts.arn
  policy = data.aws_iam_policy_document.security_alerts.json
}

resource "aws_sns_topic_subscription" "security_alert_email" {
  topic_arn = aws_sns_topic.security_alerts.arn
  protocol  = "email"
  endpoint  = var.budget_alert_email
}

resource "aws_cloudwatch_metric_alarm" "webhook_errors" {
  alarm_name          = "${local.name}-webhook-errors"
  alarm_description   = "Webhook Lambda reported one or more invocation errors."
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { FunctionName = module.compute.webhook_function_name }
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "metrics_errors" {
  alarm_name          = "${local.name}-metrics-errors"
  alarm_description   = "Metrics Lambda reported one or more invocation errors."
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { FunctionName = module.compute.metrics_function_name }
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

# These application metrics are derived from JSON slog records emitted by Go.
resource "aws_cloudwatch_log_metric_filter" "webhook_signature_rejected" {
  name           = "${local.name}-webhook-signature-rejected"
  log_group_name = "/aws/lambda/${local.name}-webhook"
  pattern        = "{ $.event = \"webhook_signature_rejected\" }"
  depends_on     = [module.compute]

  metric_transformation {
    name          = "WebhookSignatureRejected"
    namespace     = "${local.name}/Application"
    value         = "1"
    default_value = 0
  }
}

resource "aws_cloudwatch_metric_alarm" "webhook_signature_rejected" {
  alarm_name          = "${local.name}-webhook-signature-rejected"
  alarm_description   = "Five webhook deliveries with invalid HMAC signatures were observed in five minutes."
  namespace           = "${local.name}/Application"
  metric_name         = "WebhookSignatureRejected"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_log_metric_filter" "webhook_user_agent_rejected" {
  name           = "${local.name}-webhook-user-agent-rejected"
  log_group_name = "/aws/lambda/${local.name}-webhook"
  pattern        = "{ $.event = \"webhook_user_agent_rejected\" }"
  depends_on     = [module.compute]

  metric_transformation {
    name          = "WebhookUserAgentRejected"
    namespace     = "${local.name}/Application"
    value         = "1"
    default_value = 0
  }
}

resource "aws_cloudwatch_metric_alarm" "webhook_user_agent_rejected" {
  alarm_name          = "${local.name}-webhook-user-agent-rejected"
  alarm_description   = "Ten requests with a non-GitHub webhook User-Agent were observed in five minutes."
  namespace           = "${local.name}/Application"
  metric_name         = "WebhookUserAgentRejected"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 10
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_log_metric_filter" "webhook_processing_failed" {
  name           = "${local.name}-webhook-processing-failed"
  log_group_name = "/aws/lambda/${local.name}-webhook"
  pattern        = "{ $.event = \"webhook_processing_failed\" }"
  depends_on     = [module.compute]

  metric_transformation {
    name          = "WebhookProcessingFailed"
    namespace     = "${local.name}/Application"
    value         = "1"
    default_value = 0
  }
}

resource "aws_cloudwatch_metric_alarm" "webhook_processing_failed" {
  alarm_name          = "${local.name}-webhook-processing-failed"
  alarm_description   = "The webhook application logged a secret or database processing failure."
  namespace           = "${local.name}/Application"
  metric_name         = "WebhookProcessingFailed"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_log_metric_filter" "metrics_request_failed" {
  name           = "${local.name}-metrics-request-failed"
  log_group_name = "/aws/lambda/${local.name}-metrics"
  pattern        = "{ $.event = \"metrics_request_failed\" }"
  depends_on     = [module.compute]

  metric_transformation {
    name          = "MetricsRequestFailed"
    namespace     = "${local.name}/Application"
    value         = "1"
    default_value = 0
  }
}

resource "aws_cloudwatch_metric_alarm" "metrics_request_failed" {
  alarm_name          = "${local.name}-metrics-request-failed"
  alarm_description   = "The metrics application logged a database failure."
  namespace           = "${local.name}/Application"
  metric_name         = "MetricsRequestFailed"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "api_5xx" {
  alarm_name          = "${local.name}-api-5xx"
  alarm_description   = "API Gateway returned one or more server errors."
  namespace           = "AWS/ApiGateway"
  metric_name         = "5xx"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { ApiId = module.api.api_id, Stage = "$default" }
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_log_metric_filter" "access_denied" {
  name           = "${local.name}-access-denied"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ $.errorCode = \"*AccessDenied*\" }"

  metric_transformation {
    name          = "AccessDeniedEvents"
    namespace     = "Security/CloudTrail"
    value         = "1"
    default_value = 0
  }
}

resource "aws_cloudwatch_metric_alarm" "access_denied" {
  alarm_name          = "${local.name}-access-denied"
  alarm_description   = "CloudTrail recorded an AWS API access denied event."
  namespace           = "Security/CloudTrail"
  metric_name         = "AccessDeniedEvents"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]
  tags                = local.common_tags
}
