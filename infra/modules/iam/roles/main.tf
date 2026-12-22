data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "function" {
  for_each           = var.function_names
  name               = "${var.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "function" {
  for_each   = var.function_names
  role       = aws_iam_role.function[each.key].name
  policy_arn = var.policy_arns[each.key]
}

output "role_arns" {
  value = { for function_name, role in aws_iam_role.function : function_name => role.arn }
}
