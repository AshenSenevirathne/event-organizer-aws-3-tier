# ---------------------------------------------------------------------------
# The database password. Terraform makes it up, so nobody has to invent it, type it or
# send it to anyone. It isn't in the code, but it is in Secrets Manager and in the
# Terraform state, so keep the state private.
# ---------------------------------------------------------------------------
resource "random_password" "db" {
  length           = 24
  special          = true
  override_special = "!#$%^&*()-_=+[]{}" # leaves out what RDS doesn't allow: / @ " and spaces
}

# ---------------------------------------------------------------------------
# The database: PostgreSQL on Amazon RDS. AWS takes care of the server, the backups and
# the updates.
# Docs: https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_CreateDBInstance.Settings.html
# ---------------------------------------------------------------------------

# The subnets that RDS may use: only the private ones. RDS wants at least two zones, even
# for a single database.
resource "aws_db_subnet_group" "main" {
  name       = "${local.name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id
  tags       = { Name = "${local.name}-db-subnet-group" }
}

resource "aws_db_instance" "main" {
  identifier     = "${local.name}-db" # name of the database server in AWS
  engine         = var.db_engine
  engine_version = var.db_engine_version # only the major version; AWS picks the minor one
  instance_class = var.db_instance_class # size of the server

  allocated_storage = var.db_allocated_storage # disk size in GiB
  storage_encrypted = true                     # can't be turned on later

  # The first database and its admin user. The backend creates the events table itself.
  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result
  port     = var.db_port

  # Private: no public address, and only the backend may connect (see security_groups.tf).
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = var.db_multi_az # true adds a standby copy in the second zone

  # Settings for learning: easy to delete, with nothing left behind. For production, turn
  # on deletion_protection, set skip_final_snapshot to false (it then also needs a
  # final_snapshot_identifier), and keep the backups for longer.
  backup_retention_period = 1     # days that AWS keeps the automatic backups
  deletion_protection     = false # true stops everyone, even Terraform, from deleting it
  skip_final_snapshot     = true  # true means no last copy when the database is deleted
  apply_immediately       = true  # false makes changes wait for the weekly maintenance window

  tags = { Name = "${local.name}-db" }
}
