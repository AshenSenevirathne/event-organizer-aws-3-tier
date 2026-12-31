# ---------------------------------------------------------------------------
# The cluster groups the two services. With Fargate, there are no servers in it that you
# have to manage.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/clusters.html
# ---------------------------------------------------------------------------
resource "aws_ecs_cluster" "main" {
  name = "${local.name}-cluster"

  # Container Insights collects CPU, memory and network numbers in CloudWatch. AWS
  # charges for them, so you can turn this off if you don't need them.
  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

# Where the cluster may run tasks. Fargate Spot is cheaper, but AWS can stop its tasks at
# any time. The services here use normal Fargate (see launch_type).
resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]
}

# ---------------------------------------------------------------------------
# The namespace is where services find each other by name. The backend registers the name
# "backend" in it, and the frontend uses that name to reach the backend.
# An HTTP namespace is the simplest type (the "API calls" option in the Cloud Map
# console). ECS Service Connect uses it without a private DNS zone.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-connect.html
# ---------------------------------------------------------------------------
resource "aws_service_discovery_http_namespace" "main" {
  name        = var.namespace_name
  description = "Service Connect namespace for ${local.name}"
}

# ---------------------------------------------------------------------------
# Log groups: everything the containers print ends up here. Without a limit, CloudWatch
# keeps logs forever, and you keep paying for them.
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "frontend" {
  name              = "/ecs/${local.name}-frontend"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "backend" {
  name              = "/ecs/${local.name}-backend"
  retention_in_days = var.log_retention_days
}
