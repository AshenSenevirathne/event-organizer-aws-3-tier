# ---------------------------------------------------------------------------
# Secrets Manager keeps the database settings encrypted, so they aren't in the code or
# in the image. The secret is the only place the backend gets them from: when a task
# starts, ECS reads each key and passes it on as an environment variable (see
# backend_secrets in main.tf).
# Docs: https://docs.aws.amazon.com/secretsmanager/latest/userguide/intro.html
# ---------------------------------------------------------------------------
resource "aws_secretsmanager_secret" "db" {
  name        = var.secret_name
  description = "DB credentials and connection info for ${local.name}"

  # AWS normally keeps a deleted secret for 7 to 30 days, and its name stays taken. With
  # 0 it's gone at once, so you can destroy and rebuild everything on the same day.
  recovery_window_in_days = var.secret_recovery_window_days
}

# The content of the secret, as JSON. Terraform fills it in from the database and the
# generated password, so nothing is copied by hand.
resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id

  secret_string = jsonencode({
    DB_HOST     = aws_db_instance.main.address # known only after RDS has created the database
    DB_PORT     = tostring(var.db_port)        # ECS reads text, so numbers become text
    DB_USER     = var.db_username
    DB_PASSWORD = random_password.db.result
    DB_NAME     = var.db_name
    PORT        = tostring(var.backend_port) # not a secret: the port the backend listens on
  })
}
