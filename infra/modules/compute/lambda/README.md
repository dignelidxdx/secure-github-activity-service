# Lambda resources

Lambda functions are managed by the parent `compute` module in `../main.tf`.
That module builds webhook, metrics, and optional database-bootstrap functions
from the configured Linux/arm64 packages and connects them to the private
subnets, database, Secrets Manager, and CloudWatch.

The IAM role and policy definitions are currently colocated with the compute
module so Terraform can scope each function's permissions to its own resources.
