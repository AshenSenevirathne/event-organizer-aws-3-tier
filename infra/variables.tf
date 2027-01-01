###############################################################################
# All the settings of the project, in one place. Every variable has a default,
# so you don't have to set anything.
#
# To change one, create terraform.tfvars in this folder with lines such as:
#   db_multi_az = true
# Terraform loads that file automatically, and .gitignore keeps it out of Git.
# Docs: https://developer.hashicorp.com/terraform/language/values/variables
###############################################################################

###############################################################################
# General
###############################################################################

# The images must be in the same region. If you change it here, create the ECR
# repositories and push the images in that region too.
variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

# The names of the ECR repositories start with it too: main.tf looks for
# <project>-frontend and <project>-backend.
# Choose the name before the first apply. Most AWS resources can't be renamed, so
# Terraform would delete them and create new ones.
variable "project" {
  description = "Project name, used as a prefix for resource names and tags."
  type        = string
  default     = "event-organizer"
}

###############################################################################
# Networking
###############################################################################

# The private address range of the network. vpc.tf cuts the subnets out of it.
variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

# The load balancer and the database both need at least two zones.
variable "az_count" {
  description = "Number of Availability Zones to spread subnets across (2 recommended)."
  type        = number
  default     = 2
}

# The app has no sign-in, so everyone who finds its address can add events. With your own
# IP address here, only you can open it.
variable "allowed_cidr" {
  description = "Who can open the app. Use your own IP (x.x.x.x/32) while testing."
  type        = string
  default     = "0.0.0.0/0"
}

###############################################################################
# Container images (stored in ECR)
###############################################################################

# Push the images with this tag. main.tf then looks up the exact image behind it.
variable "image_tag" {
  description = "Tag of the frontend and backend images to deploy from ECR."
  type        = string
  default     = "latest"
}

# Must be the same as "listen" in frontend/nginx.conf.template. Visitors don't see this
# port: they use port 80 of the load balancer.
variable "frontend_port" {
  description = "Port the frontend (nginx) listens on. The nginx config uses 'listen 8080'."
  type        = number
  default     = 8080
}

# The backend gets this number in the environment variable PORT (see secrets.tf).
variable "backend_port" {
  description = "Port the backend listens on."
  type        = number
  default     = 5000
}

###############################################################################
# Task sizing
# You pay for the CPU and memory you reserve, even if the app doesn't use them.
# Fargate only accepts certain pairs. With 256 CPU units, for example, a task can
# have 512, 1024 or 2048 MiB of memory.
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-cpu-memory-error.html
###############################################################################

variable "frontend_cpu" {
  description = "Fargate CPU units for the frontend task (256 = 0.25 vCPU)."
  type        = string
  default     = "256"
}

variable "frontend_memory" {
  description = "Fargate memory (MiB) for the frontend task."
  type        = string
  default     = "512"
}

variable "backend_cpu" {
  description = "Fargate CPU units for the backend task (512 = 0.5 vCPU)."
  type        = string
  default     = "512"
}

variable "backend_memory" {
  description = "Fargate memory (MiB) for the backend task."
  type        = string
  default     = "1024"
}

###############################################################################
# Scaling
# With three tasks in two zones, a service still has running tasks when one stops
# or a whole zone has a problem. autoscaling.tf explains how the scaling works.
###############################################################################

# Only used when the service is created. After that, auto scaling decides.
variable "desired_count" {
  description = "Initial number of tasks per service."
  type        = number
  default     = 3
}

variable "min_capacity" {
  description = "Minimum tasks per service (autoscaling floor)."
  type        = number
  default     = 3
}

# This limit also keeps your bill under control on a very busy day.
variable "max_capacity" {
  description = "Maximum tasks per service (autoscaling ceiling)."
  type        = number
  default     = 10
}

# A lower number adds tasks earlier, which costs more. A higher number leaves less room
# for a sudden rush of visitors.
variable "cpu_target" {
  description = "Target average CPU utilization (%) for autoscaling."
  type        = number
  default     = 70
}

###############################################################################
# RDS
###############################################################################

variable "db_engine" {
  description = "RDS engine. The backend only supports PostgreSQL."
  type        = string
  default     = "postgres"
}

# The same version on your computer and on AWS means fewer surprises.
variable "db_engine_version" {
  description = "PostgreSQL major version. Matches docker-compose.yml."
  type        = string
  default     = "17"
}

variable "db_port" {
  description = "Database port."
  type        = number
  default     = 5432
}

# The size of the database server. This is a small, cheap one for learning.
variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

# You can make the disk bigger later, but not smaller.
variable "db_allocated_storage" {
  description = "Allocated storage in GiB."
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Initial database name created inside the instance."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "RDS master username. ('admin' is reserved on some engines - avoid it.)"
  type        = string
  default     = "appadmin"
}

# Multi-AZ keeps a standby copy in a second zone, which takes over if the first one
# fails. It costs about twice as much.
variable "db_multi_az" {
  description = "Enable Multi-AZ for the database (recommended true for production)."
  type        = bool
  default     = false
}

###############################################################################
# Secrets Manager
###############################################################################

# The slashes have no special meaning. They only keep the names tidy:
# environment/app/purpose.
variable "secret_name" {
  description = "Name of the Secrets Manager secret. It must not exist yet."
  type        = string
  default     = "prod/app/db"
}

# As long as a deleted secret can be recovered, its name stays taken (see secrets.tf).
variable "secret_recovery_window_days" {
  description = "Recovery window on delete. 0 = force-delete immediately (dev). Use 7-30 in prod."
  type        = number
  default     = 0
}

###############################################################################
# Service Connect
###############################################################################

# Services in the same namespace can find each other by name (see ecs_cluster.tf).
variable "namespace_name" {
  description = "Cloud Map HTTP namespace name used by ECS Service Connect."
  type        = string
  default     = "app"
}

# With the default, the frontend calls http://backend:5000 (see ecs_backend.tf).
variable "backend_dns_alias" {
  description = "Service Connect name of the backend. Passed to the frontend in BACKEND_URL."
  type        = string
  default     = "backend"
}

###############################################################################
# Logging
###############################################################################

# AWS only accepts certain numbers, such as 1, 7, 14, 30 or 90.
variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 14
}
