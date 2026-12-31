# ---------------------------------------------------------------------------
# The load balancer gives the app one public address, while tasks come and go behind it.
# Only the frontend is connected to it. nginx passes /api on to the backend through
# Service Connect, so nobody can reach the backend from the internet.
# Docs: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/introduction.html
# ---------------------------------------------------------------------------
resource "aws_lb" "main" {
  name               = "${local.name}-alb"
  internal           = false         # false means that it's reachable from the internet
  load_balancer_type = "application" # made for HTTP and HTTPS
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id # all public subnets, one in each zone

  tags = { Name = "${local.name}-alb" }
}

# ---------------------------------------------------------------------------
# The target group is the list of frontend tasks that may get visitors. ECS adds every
# new task to it and removes the ones that stop (see load_balancer in ecs_frontend.tf).
# ---------------------------------------------------------------------------
resource "aws_lb_target_group" "frontend" {
  name        = "${local.name}-frontend-tg"
  port        = var.frontend_port
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip" # every Fargate task has its own IP address (awsvpc networking)

  # The load balancer keeps asking every task for "/". nginx answers without the API or
  # the database, so a database problem doesn't make healthy frontend tasks look broken.
  # Docs: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html
  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200-399" # answers that count as healthy
    interval            = 30        # seconds between two checks
    timeout             = 5         # no answer after 5 seconds counts as a failed check
    healthy_threshold   = 2         # good answers in a row until a failed task is used again
    unhealthy_threshold = 3         # failed checks in a row until a task gets no visitors
  }

  # How many seconds a stopping task gets to finish its last requests. The default is
  # 300, which would make every release take minutes longer.
  deregistration_delay = 30

  tags = { Name = "${local.name}-frontend-tg" }
}

# ---------------------------------------------------------------------------
# The listener waits for visitors on port 80 and sends them to the target group.
# For HTTPS, add a second listener on port 443 with a certificate from ACM.
# ---------------------------------------------------------------------------
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80 # visitors use port 80; nginx itself listens on frontend_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}
