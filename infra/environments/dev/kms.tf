resource "aws_kms_key" "application_data" {
  description             = "Encrypts development RDS data and application secrets"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags                    = local.common_tags
}

resource "aws_kms_alias" "application_data" {
  name          = "alias/${local.name}-application-data"
  target_key_id = aws_kms_key.application_data.key_id
}
