# Main Terraform Configuration for ECS Deployment
# Environment: Development

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }

  # Uncomment to use S3 backend for state management
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "dev/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "terraform-state-lock"
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

# Data source for availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC Module
module "vpc" {
  source = "../../modules/vpc"

  project_name     = var.project_name
  environment      = var.environment
  region           = var.aws_region
  vpc_cidr         = var.vpc_cidr
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)

  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  database_subnet_cidrs = var.database_subnet_cidrs

  enable_nat_gateway   = var.enable_nat_gateway
  enable_vpc_endpoints = var.enable_vpc_endpoints
}

# ECR Module
module "ecr" {
  source = "../../modules/ecr"

  repository_name        = var.ecr_repository_name
  environment            = var.environment
  image_tag_mutability   = var.ecr_image_tag_mutability
  scan_on_push          = var.ecr_scan_on_push
  image_count_limit     = var.ecr_image_count_limit
  github_oidc_role_arn  = var.github_oidc_role_arn
}

# ALB Module
module "alb" {
  source = "../../modules/alb"

  project_name       = var.project_name
  environment        = var.environment
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  container_port     = var.container_port
  health_check_path  = var.health_check_path

  enable_deletion_protection = var.alb_enable_deletion_protection
}

# ECS Module (depends on RDS for security group)
module "ecs" {
  source = "../../modules/ecs"

  project_name          = var.project_name
  environment           = var.environment
  region                = var.aws_region
  vpc_id                = module.vpc.vpc_id
  private_subnet_ids    = module.vpc.private_subnet_ids
  alb_security_group_id = module.alb.alb_security_group_id
  target_group_arn      = module.alb.target_group_arn

  container_name  = var.container_name
  container_image = var.container_image != "" ? var.container_image : "${module.ecr.repository_url}:latest"
  container_port  = var.container_port

  task_cpu    = var.task_cpu
  task_memory = var.task_memory

  desired_count = var.desired_count

  environment_variables = var.environment_variables
  db_secret_arn        = module.rds.secret_arn
  health_check_command = var.health_check_command

  log_retention_days       = var.log_retention_days
  enable_container_insights = var.enable_container_insights

  enable_autoscaling   = var.enable_autoscaling
  min_capacity         = var.min_capacity
  max_capacity         = var.max_capacity
  cpu_target_value     = var.cpu_target_value
  memory_target_value  = var.memory_target_value

  depends_on = [module.rds]
}

# RDS Module
module "rds" {
  source = "../../modules/rds"

  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  database_subnet_ids   = module.vpc.database_subnet_ids
  ecs_security_group_id = module.ecs.ecs_security_group_id

  engine_version        = var.rds_engine_version
  instance_class        = var.rds_instance_class
  allocated_storage     = var.rds_allocated_storage
  max_allocated_storage = var.rds_max_allocated_storage
  storage_type          = var.rds_storage_type

  db_name     = var.db_name
  db_username = var.db_username

  multi_az                = var.rds_multi_az
  backup_retention_period = var.rds_backup_retention_period
  skip_final_snapshot     = var.rds_skip_final_snapshot
  deletion_protection     = var.rds_deletion_protection
  monitoring_interval     = var.rds_monitoring_interval
}
