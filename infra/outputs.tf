# ---------------------------------------------------------------------------
# Outputs: values that only exist after the deployment. Terraform prints them after every
# apply. To see one again, run "terraform output application_url" in this folder.
# Docs: https://developer.hashicorp.com/terraform/language/values/outputs
# ---------------------------------------------------------------------------

# The address of the app. The tasks need a few minutes after the first apply to start.
output "application_url" {
  description = "Open this in a browser once frontend targets are healthy."
  value       = "http://${aws_lb.main.dns_name}"
}

# The same address without "http://". You need it to point your own domain to the app.
output "alb_dns_name" {
  description = "DNS name of the public Application Load Balancer."
  value       = aws_lb.main.dns_name
}

# You can't connect to it from your computer, because the database is private.
output "rds_endpoint" {
  description = "RDS instance endpoint (host)."
  value       = aws_db_instance.main.address
}

# Only the identifier of the secret. The password itself is never printed.
output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret holding DB credentials."
  value       = aws_secretsmanager_secret.db.arn
}

# For AWS CLI commands, such as "aws ecs list-tasks --cluster <name>".
output "cluster_name" {
  description = "ECS cluster name."
  value       = aws_ecs_cluster.main.name
}

# The namespace in which the name "backend" is registered.
output "service_connect_namespace" {
  description = "Cloud Map HTTP namespace ARN used by Service Connect."
  value       = aws_service_discovery_http_namespace.main.arn
}

# This name only works inside the ECS tasks, not in your browser.
output "backend_dns_alias" {
  description = "Internal name the frontend nginx resolves via Service Connect."
  value       = "${var.backend_dns_alias}:${var.backend_port}"
}
