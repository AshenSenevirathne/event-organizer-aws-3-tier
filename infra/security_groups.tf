# ---------------------------------------------------------------------------
# Security groups are firewalls around resources. Nothing gets in unless a rule allows
# it. Replies to allowed traffic are always let through.
#
# These four form a chain. Each one accepts traffic only from the one before it:
#   internet -> ALB (80) -> frontend (8080) -> backend (5000) -> RDS (5432)
#
# After the ALB, the rules name another security group as the source, and not IP
# addresses, because every new task gets a new IP address.
# Docs: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# 1. Load balancer (ALB): the only part that visitors can reach.
# ---------------------------------------------------------------------------
resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "Public ALB - allows inbound HTTP from the internet"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-alb-sg" }
}

# Everyone may open the app. To let in only yourself while you test, use your own
# address instead, such as ["203.0.113.10/32"].
resource "aws_security_group_rule" "alb_ingress_http" {
  type              = "ingress" # incoming traffic
  security_group_id = aws_security_group.alb.id
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"] # every address
  description       = "HTTP from internet"
}

# For HTTPS, add a 443 ingress rule here and an ACM cert on the listener.

# AWS allows all outgoing traffic by default, but Terraform removes that rule when it
# creates a group. That's why each group needs a rule like this one.
resource "aws_security_group_rule" "alb_egress_all" {
  type              = "egress" # outgoing traffic
  security_group_id = aws_security_group.alb.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1" # all protocols and all ports
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "All outbound"
}

# ---------------------------------------------------------------------------
# 2. Frontend: only the load balancer may reach nginx.
# ---------------------------------------------------------------------------
resource "aws_security_group" "frontend" {
  name        = "${local.name}-frontend-sg"
  description = "Frontend tasks - inbound only from the ALB"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-frontend-sg" }
}

resource "aws_security_group_rule" "frontend_ingress_from_alb" {
  type                     = "ingress"
  security_group_id        = aws_security_group.frontend.id
  from_port                = var.frontend_port # from = to: only this one port
  to_port                  = var.frontend_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.alb.id # whoever has the ALB's group
  description              = "HTTP from ALB"
}

# nginx calls the backend, and ECS downloads the image and sends the logs.
resource "aws_security_group_rule" "frontend_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.frontend.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "All outbound (image pulls, Service Connect to backend)"
}

# ---------------------------------------------------------------------------
# 3. Backend: only the frontend may call the API. With Service Connect, the calls go
#    straight from a frontend task to a backend task, so this rule is enough.
# ---------------------------------------------------------------------------
resource "aws_security_group" "backend" {
  name        = "${local.name}-backend-sg"
  description = "Backend tasks - inbound only from the frontend"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-backend-sg" }
}

resource "aws_security_group_rule" "backend_ingress_from_frontend" {
  type                     = "ingress"
  security_group_id        = aws_security_group.backend.id
  from_port                = var.backend_port
  to_port                  = var.backend_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.frontend.id
  description              = "App traffic from frontend via Service Connect"
}

# The backend connects to the database, and ECS downloads the image, reads the secret
# and sends the logs.
resource "aws_security_group_rule" "backend_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.backend.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "All outbound (image pulls, RDS, secrets)"
}

# ---------------------------------------------------------------------------
# 4. Database: only the backend may connect to it.
# ---------------------------------------------------------------------------
resource "aws_security_group" "rds" {
  name        = "${local.name}-rds-sg"
  description = "RDS - inbound only from the backend"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-rds-sg" }
}

resource "aws_security_group_rule" "rds_ingress_from_backend" {
  type                     = "ingress"
  security_group_id        = aws_security_group.rds.id
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.backend.id
  description              = "DB access from backend only"
}

# The app works without this rule too: the database only answers, and replies are
# always let through.
resource "aws_security_group_rule" "rds_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.rds.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "All outbound"
}
