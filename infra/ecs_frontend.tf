# ---------------------------------------------------------------------------
# Frontend task definition: nginx, which serves the React app and passes /api on to the
# backend. This file works like ecs_backend.tf, so it only explains the differences.
# ---------------------------------------------------------------------------
resource "aws_ecs_task_definition" "frontend" {
  family                   = "${local.name}-frontend"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.frontend_cpu
  memory                   = var.frontend_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([
    {
      name      = "frontend"
      image     = data.aws_ecr_image.app["frontend"].image_uri
      essential = true

      portMappings = [
        {
          name          = local.frontend_port_name
          containerPort = var.frontend_port
          protocol      = "tcp"
          appProtocol   = "http"
        }
      ]

      # The address that nginx passes /api on to. It's built from the same variables that
      # name the backend, so the two can't drift apart.
      # There are no secrets here: the frontend doesn't need the database password, so it
      # doesn't get it.
      environment = [
        {
          name  = "BACKEND_URL"
          value = "http://${var.backend_dns_alias}:${var.backend_port}"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.frontend.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "frontend"
        }
      }
    }
  ])
}

# ---------------------------------------------------------------------------
# Frontend service: the only one that gets requests from the load balancer.
# ---------------------------------------------------------------------------
resource "aws_ecs_service" "frontend" {
  name            = "${local.name}-frontend"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.frontend.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  # Private too: visitors reach the tasks only through the load balancer.
  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.frontend.id]
    assign_public_ip = false
  }

  # ECS adds every new task to the target group, and removes it again when it stops.
  # Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/alb.html
  load_balancer {
    target_group_arn = aws_lb_target_group.frontend.arn
    container_name   = "frontend"        # the name of the container in the task definition
    container_port   = var.frontend_port # the port that nginx listens on
  }

  # The frontend only uses the name "backend" and offers none itself, so there's no
  # service block here. ECS still adds the proxy that finds "backend".
  service_connect_configuration {
    enabled   = true
    namespace = aws_service_discovery_http_namespace.main.arn
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # A new task gets 60 seconds to start before a failed health check counts.
  health_check_grace_period_seconds = 60

  # Auto scaling decides about the number of tasks, as for the backend.
  lifecycle {
    ignore_changes = [desired_count]
  }

  # What has to exist first:
  # - Listener: it connects the target group to the load balancer. Before that, ECS can't
  #   add tasks to the target group.
  # - NAT gateway: the way to ECR, as for the backend.
  # - Backend: nginx looks up the name "backend" when it starts, and a task can only find
  #   names that were registered before it started.
  depends_on = [
    aws_lb_listener.http,
    aws_nat_gateway.main,
    aws_ecs_service.backend
  ]
}
