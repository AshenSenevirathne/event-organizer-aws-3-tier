# ---------------------------------------------------------------------------
# Settings for Terraform itself: the plugins it needs, and where it keeps its state.
# ---------------------------------------------------------------------------
terraform {
  # Providers are the plugins that Terraform uses to talk to a platform.
  required_providers {
    # Creates all the AWS resources. "~> 6.0" means any 6.x version, but not 7.
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }

    # Makes up the database password (see rds.tf).
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }

  # The state is Terraform's list of everything it created. In S3, it's safe if your
  # computer breaks, and a whole team can use it.
  # The bucket must exist before you run "terraform init". A backend block can't use
  # variables, so the values are written out here.
  # Docs: https://developer.hashicorp.com/terraform/language/backend/s3
  backend "s3" {
    bucket       = "event-organizer-tf-backend"
    key          = "infra/terraform.tfstate" # path of the state file inside the bucket
    region       = "us-east-1"
    encrypt      = true # the state also contains the database password
    use_lockfile = true # only one person can change the state at a time (Terraform 1.10+)
  }
}

# Connects to AWS with the credentials of your AWS CLI, so no keys are written here.
provider "aws" {
  region = var.region

  # These tags go on every resource that supports tags. In the console, they show what
  # belongs to this project, and that it shouldn't be changed by hand.
  default_tags {
    tags = {
      Environment = "PROD"
      Project     = var.project
      ManagedBy   = "Terraform"
    }
  }
}
