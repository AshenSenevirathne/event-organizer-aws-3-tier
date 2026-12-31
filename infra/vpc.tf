# ---------------------------------------------------------------------------
# The VPC: our own private network inside AWS.
# The load balancer goes into the public subnets, where visitors can reach it. The
# containers and the database go into the private subnets, where nothing on the
# internet can open a connection to them.
# Docs: https://docs.aws.amazon.com/vpc/latest/userguide/what-is-amazon-vpc.html
# ---------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr # 10.0.0.0/16 gives us 65,536 private addresses
  enable_dns_support   = true         # tasks can look up names, such as the database address
  enable_dns_hostnames = true         # resources with a public IP address also get a DNS name

  tags = { Name = "${local.name}-vpc" }
}

# The VPC's door to the internet. Only the public subnets have a route to it.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${local.name}-igw" }
}

# ---------------------------------------------------------------------------
# Public subnets, for the load balancer and the NAT gateway.
# There's one in each Availability Zone (a separate group of data centres), because a
# load balancer needs at least two zones.
# cidrsubnet cuts a small range out of the big one: /16 plus 8 is /24, or 256 addresses.
# ---------------------------------------------------------------------------
resource "aws_subnet" "public" {
  count                   = var.az_count # one subnet for each zone: count.index is 0, then 1
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index) # 10.0.0.0/24, 10.0.1.0/24
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = true # what starts in this subnet gets a public IP address

  tags = { Name = "${local.name}-public-${count.index}" }
}

# ---------------------------------------------------------------------------
# Private subnets, for the ECS tasks and the database.
# The "+ 10" only leaves a gap, so you can tell the two kinds of subnets apart.
# ---------------------------------------------------------------------------
resource "aws_subnet" "private" {
  count             = var.az_count
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10) # 10.0.10.0/24, 10.0.11.0/24
  availability_zone = local.azs[count.index]

  tags = { Name = "${local.name}-private-${count.index}" }
}

# ---------------------------------------------------------------------------
# NAT gateway: lets the private subnets open connections to the outside, to download
# images from ECR, read the secret and send logs. Nothing outside can connect to them.
# This one is zonal: it runs in one public subnet and serves both zones. In production,
# use a regional NAT gateway or one in each zone, so that a problem in one zone doesn't
# cut off the tasks in the other.
# Docs: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html
# ---------------------------------------------------------------------------

# The fixed public IP address that the NAT gateway uses.
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${local.name}-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id # it has to be in a public subnet
  tags          = { Name = "${local.name}-nat" }

  # A NAT gateway only works when the VPC already has an internet gateway.
  depends_on = [aws_internet_gateway.main]
}

# ---------------------------------------------------------------------------
# Route tables decide where traffic goes. "0.0.0.0/0" means every address outside the
# VPC. This one route is what makes a subnet public or private:
#   public subnets  -> internet gateway (in both directions)
#   private subnets -> NAT gateway (only connections from the inside)
# Traffic inside the VPC doesn't need a route here, because AWS adds it by itself.
# Docs: https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Route_Tables.html
# ---------------------------------------------------------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${local.name}-public-rt" }
}

# Connects each public subnet to the public route table.
resource "aws_route_table_association" "public" {
  count          = var.az_count
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = { Name = "${local.name}-private-rt" }
}

# Connects each private subnet to the private route table.
resource "aws_route_table_association" "private" {
  count          = var.az_count
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
