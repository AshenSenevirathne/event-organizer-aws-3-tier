# ---------------------------------------------------------------------------
# ECS knows two kinds of roles, and they're easy to mix up:
#   execution role -> ECS itself uses it to START a task
#   task role      -> the app's own code uses it while it RUNS
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html
# ---------------------------------------------------------------------------

# Who may use the two roles: only ECS tasks.
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# ---------------------------------------------------------------------------
# Execution role: ECS uses it to download the image, read the secret and write the
# logs, all BEFORE the app starts. If a permission is missing, the tasks stop at once,
# often with "ResourceInitializationError".
# ---------------------------------------------------------------------------
resource "aws_iam_role" "execution" {
  name               = "${local.name}-ecs-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

# A ready-made policy from AWS: download images from ECR and write logs.
resource "aws_iam_role_policy_attachment" "execution_managed" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# That policy doesn't include secrets, so this adds the permission to read one. It names
# our secret and not "*", so the role can't read any other secret in the account.
data "aws_iam_policy_document" "secrets_access" {
  statement {
    sid       = "ReadDbSecret" # a name for this statement, only for people
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.db.arn]
  }
}

# Adds the permission to the execution role.
resource "aws_iam_role_policy" "execution_secrets" {
  name   = "${local.name}-read-db-secret"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.secrets_access.json
}

# ---------------------------------------------------------------------------
# Task role: it has no permissions, because this app never calls AWS. If yours needs S3
# or another service, add the permission here, and not to the execution role.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-iam-roles.html
# ---------------------------------------------------------------------------
resource "aws_iam_role" "task" {
  name               = "${local.name}-ecs-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}
