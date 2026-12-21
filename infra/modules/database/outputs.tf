output "address" { value = aws_db_instance.this.address }
output "port" { value = aws_db_instance.this.port }
output "resource_id" { value = aws_db_instance.this.resource_id }
output "master_secret_arn" { value = aws_db_instance.this.master_user_secret[0].secret_arn }
