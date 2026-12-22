module "policies" {
  source = "./policies"

  name                      = var.name
  region                    = var.region
  partition                 = var.partition
  account_id                = var.account_id
  function_names            = var.function_names
  log_group_arns            = var.log_group_arns
  database_iam_user_arns    = var.database_iam_user_arns
  webhook_secret_arn        = var.webhook_secret_arn
  master_secret_arn         = var.master_secret_arn
  kms_key_arn               = var.kms_key_arn
  enable_database_bootstrap = var.enable_database_bootstrap
}

module "roles" {
  source = "./roles"

  name           = var.name
  function_names = var.function_names
  policy_arns    = module.policies.policy_arns
  tags           = var.tags
}

output "role_arns" { value = module.roles.role_arns }
