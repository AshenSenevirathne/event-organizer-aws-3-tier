# ---------------------------------------------------------------------------
# Security groups are firewalls around resources. Nothing gets in unless a rule allows
# it. Replies to allowed traffic are always let through.
#
# These four form a chain. Each one accepts traffic only from the one before it:
#   internet -> ALB (80) -> frontend (8080) -> backend (5000) -> RDS (5432)
# Docs: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html
# ---------------------------------------------------------------------------

# 1. Load balancer (ALB): the only part that visitors can reach.
resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "Public ALB: HTTP from the internet"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-alb-sg" }
}

# 2. Frontend: only the load balancer may reach nginx.
resource "aws_security_group" "frontend" {
  name        = "${local.name}-frontend-sg"
  description = "Frontend tasks: inbound only from the ALB"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-frontend-sg" }
}

# 3. Backend: only the frontend may call the API.
resource "aws_security_group" "backend" {
  name        = "${local.name}-backend-sg"
  description = "Backend tasks: inbound only from the frontend"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-backend-sg" }
}

# 4. Database: only the backend may connect to it.
resource "aws_security_group" "rds" {
  name        = "${local.name}-rds-sg"
  description = "RDS: inbound only from the backend"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${local.name}-rds-sg" }
}

# ---------------------------------------------------------------------------
# Inbound rules: who may open a connection to each group.
# Except for the first one, they name another security group as the source, and not IP
# addresses, because every new task gets a new IP address.
# ---------------------------------------------------------------------------

# Visitors open the app over HTTP. allowed_cidr decides who may do that.
# For HTTPS, add a rule for port 443 here and a listener with a certificate in alb.tf.
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from the allowed addresses"
  cidr_ipv4         = var.allowed_cidr
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# The load balancer passes the visitors on to nginx.
resource "aws_vpc_security_group_ingress_rule" "frontend_from_alb" {
  security_group_id            = aws_security_group.frontend.id
  description                  = "HTTP from the ALB"
  referenced_security_group_id = aws_security_group.alb.id # whoever has the ALB's group
  from_port                    = var.frontend_port         # from = to: only this one port
  to_port                      = var.frontend_port
  ip_protocol                  = "tcp"
}

# nginx passes the API calls on. With Service Connect, they go straight from a frontend
# task to a backend task, so this rule is enough.
resource "aws_vpc_security_group_ingress_rule" "backend_from_frontend" {
  security_group_id            = aws_security_group.backend.id
  description                  = "API calls from the frontend (Service Connect)"
  referenced_security_group_id = aws_security_group.frontend.id
  from_port                    = var.backend_port
  to_port                      = var.backend_port
  ip_protocol                  = "tcp"
}

# The backend reads and saves the events.
resource "aws_vpc_security_group_ingress_rule" "rds_from_backend" {
  security_group_id            = aws_security_group.rds.id
  description                  = "PostgreSQL from the backend"
  referenced_security_group_id = aws_security_group.backend.id
  from_port                    = var.db_port
  to_port                      = var.db_port
  ip_protocol                  = "tcp"
}

# ---------------------------------------------------------------------------
# Outbound rules: who may open connections to others. AWS allows all outgoing traffic
# by default, but Terraform removes that rule when it creates a group, so it's added
# here for the ALB and the tasks. They need it to reach the next tier, download images,
# read the secret and send logs.
# The database gets no outbound rule, because it only answers.
# ---------------------------------------------------------------------------
resource "aws_vpc_security_group_egress_rule" "all" {
  # Creates the same rule once for each of these groups.
  for_each = {
    alb      = aws_security_group.alb.id
    frontend = aws_security_group.frontend.id
    backend  = aws_security_group.backend.id
  }

  security_group_id = each.value
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0" # every address
  ip_protocol       = "-1"        # all protocols and all ports
}
