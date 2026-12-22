locals {
  role_policy_statements = {
    for function_name in var.function_names : function_name => concat(
      [
        {
          Effect   = "Allow"
          Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
          Resource = var.log_group_arns[function_name]
        },
        {
          Effect = "Allow"
          Action = [
            "ec2:CreateNetworkInterface", "ec2:DeleteNetworkInterface",
            "ec2:DescribeSubnets", "ec2:DescribeNetworkInterfaces",
            "ec2:AssignPrivateIpAddresses", "ec2:UnassignPrivateIpAddresses"
          ]
          Resource = "*"
        }
      ],
      [for statement in [{
        Effect   = "Allow"
        Action   = ["rds-db:connect"]
        Resource = lookup(var.database_iam_user_arns, function_name, "")
      }] : statement if contains(["webhook", "metrics"], function_name)],
      [for statement in [{
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = var.webhook_secret_arn
        }, {
        Effect    = "Allow"
        Action    = ["kms:Decrypt"]
        Resource  = var.kms_key_arn
        Condition = { StringEquals = { "kms:EncryptionContext:SecretARN" = var.webhook_secret_arn } }
      }] : statement if function_name == "webhook"],
      [for statement in [{
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = var.master_secret_arn
        }, {
        Effect    = "Allow"
        Action    = ["kms:Decrypt"]
        Resource  = var.kms_key_arn
        Condition = { StringEquals = { "kms:EncryptionContext:SecretARN" = var.master_secret_arn } }
      }] : statement if function_name == "bootstrap"]
    )
  }
}

resource "aws_iam_policy" "function" {
  for_each = local.role_policy_statements
  name     = "${var.name}-${each.key}-execution"
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = each.value
  })
}

output "policy_arns" {
  value = { for function_name, policy in aws_iam_policy.function : function_name => policy.arn }
}
