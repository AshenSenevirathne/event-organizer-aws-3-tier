# ---------------------------------------------------------------------------
# Lookups: things that already exist in AWS. Terraform only reads them.
# ---------------------------------------------------------------------------

# The Availability Zones of the region, so no zone names are written into the code.
data "aws_availability_zones" "available" {
  state = "available"
}

# The frontend and backend images you pushed to ECR. image_uri contains the digest,
# a fingerprint of the exact image. When you push a new image, the digest changes, and
# the next "terraform apply" rolls it out, even if the tag is still "latest".
# If the images aren't in ECR yet, you get "reading ECR Images: couldn't find resource".
data "aws_ecr_image" "app" {
  for_each = toset(["frontend", "backend"]) # one lookup for each image

  repository_name = "${var.project}-${each.key}"
  image_tag       = var.image_tag
}

# ---------------------------------------------------------------------------
# Locals: names and lists that several files use, defined once.
# ---------------------------------------------------------------------------
locals {
  # Every resource name starts with this, for example event-organizer-alb.
  name = var.project

  # The first az_count zones of the region, for example us-east-1a and us-east-1b.
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  # Names for the container ports. ECS Service Connect finds a port by its name.
  backend_port_name  = "backend-${var.backend_port}"
  frontend_port_name = "frontend-${var.frontend_port}"

  # The keys inside the secret (see secrets.tf). The backend gets each one as an
  # environment variable with the same name.
  db_secret_keys = ["DB_HOST", "DB_PORT", "DB_USER", "DB_PASSWORD", "DB_NAME", "PORT"]

  # The same list in the form that ECS expects. "<secret ARN>:DB_HOST::" means: read only
  # the key DB_HOST. The two empty places at the end are for a version of the secret.
  # Empty means the current one.
  # Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/secrets-envvar-secrets-manager.html
  backend_secrets = [
    for k in local.db_secret_keys : {
      name      = k
      valueFrom = "${aws_secretsmanager_secret.db.arn}:${k}::"
    }
  ]
}
