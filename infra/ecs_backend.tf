# ---------------------------------------------------------------------------
# Backend task definition: the recipe for one task (image, size, settings and logs).
# Every change creates a new revision, and the service below then replaces the running
# tasks with new ones.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_definitions.html
# ---------------------------------------------------------------------------
resource "aws_ecs_task_definition" "backend" {
  family                   = "${local.name}-backend" # the name that all revisions share
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc" # every task gets its own IP address; Fargate needs this
  cpu                      = var.backend_cpu
  memory                   = var.backend_memory
  execution_role_arn       = aws_iam_role.execution.arn # ECS uses it to start the task
  task_role_arn            = aws_iam_role.task.arn      # the app's own code uses it

  # The containers of the task. ECS wants this list as JSON, and jsonencode writes it.
  container_definitions = jsonencode([
    {
      name      = "backend"
      image     = data.aws_ecr_image.app["backend"].image_uri # the exact image (see main.tf)
      essential = true                                        # if it stops, the whole task stops

      # Service Connect finds this port by its name, so the name is required.
      portMappings = [
        {
          name          = local.backend_port_name
          containerPort = var.backend_port
          protocol      = "tcp"
          appProtocol   = "http" # Service Connect then also measures requests and errors
        }
      ]

      # Normal settings. Everyone who can open the task definition can read them, so
      # never put a password here.
      # RDS for PostgreSQL only accepts encrypted connections by default, so the backend
      # has to use SSL.
      environment = [
        {
          name  = "DB_SSL"
          value = "true"
        }
      ]

      # Secret settings: the six keys from main.tf. The task definition only holds the
      # place where ECS finds each value, so the password isn't visible in the console.
      # ECS reads the values once, when a task starts. After you change the secret, the
      # running tasks keep the old values until you replace them.
      secrets = local.backend_secrets

      # Sends everything the app prints to CloudWatch Logs. Every task gets its own log
      # stream, named backend/backend/<task ID>.
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.backend.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "backend"
        }
      }
    }
  ])
}

# ---------------------------------------------------------------------------
# Backend service: keeps the wanted number of tasks running, and replaces any that stop.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs_services.html
# ---------------------------------------------------------------------------
resource "aws_ecs_service" "backend" {
  name            = "${local.name}-backend"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.backend.arn # the newest revision
  desired_count   = var.desired_count                   # only at the start (see lifecycle)
  launch_type     = "FARGATE"                           # no servers to manage

  # The tasks run in the private subnets, without public addresses. Fargate tries to spread
  # them over both zones, so a problem in one zone doesn't stop them all.
  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.backend.id]
    assign_public_ip = false
  }

  # Registers the name "backend" in the namespace, so the frontend can call
  # http://backend:5000. ECS also adds a small proxy to every task, and the proxies in the
  # frontend tasks spread the calls over all healthy backend tasks.
  # Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-connect-concepts-deploy.html
  service_connect_configuration {
    enabled   = true
    namespace = aws_service_discovery_http_namespace.main.arn

    service {
      port_name      = local.backend_port_name # the named port of the task definition
      discovery_name = var.backend_dns_alias   # the name of this service in Cloud Map

      # The address that other services use: http://<dns_name>:<port>
      client_alias {
        port     = var.backend_port
        dns_name = var.backend_dns_alias
      }
    }

    # The logs of the proxy. They go to the same log group as the logs of the app.
    log_configuration {
      log_driver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.backend.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "service-connect"
      }
    }
  }

  # If the tasks of a new version can't start, ECS stops the release and goes back to the
  # last version that worked.
  # Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-circuit-breaker.html
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Auto scaling changes the number of tasks while the app runs. Without this, the next
  # "terraform apply" would set it back to desired_count.
  lifecycle {
    ignore_changes = [desired_count]
  }

  # Terraform works out the order from the references between the resources. These two
  # aren't mentioned above, but no task can start without them: the NAT gateway is the way
  # to ECR, and the secret must already have its content.
  depends_on = [
    aws_nat_gateway.main,
    aws_secretsmanager_secret_version.db
  ]
}
