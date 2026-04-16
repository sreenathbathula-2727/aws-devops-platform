##############################################################################
# Staging Environment
##############################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    bucket         = "aws-devops-platform-tfstate-staging"
    key            = "staging/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "aws-devops-platform-tflock"
  }
}

provider "aws" {
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.aws_account_id}:role/terraform-deploy-role"
    session_name = "terraform-staging"
  }

  default_tags {
    tags = {
      Environment = "staging"
      Project     = "aws-devops-platform"
      ManagedBy   = "terraform"
      CostCenter  = "engineering"
      Owner       = "sreenath-bathula"
    }
  }
}

module "vpc" {
  source = "../../modules/vpc"

  name               = "${var.project}-${var.environment}"
  vpc_cidr           = var.vpc_cidr
  cluster_name       = "${var.project}-${var.environment}"
  single_nat_gateway = false  # HA: one NAT per AZ
  enable_flow_logs   = true
  flow_log_retention_days = 30

  tags = {
    Environment = var.environment
    Project     = var.project
  }
}

module "ecr" {
  source = "../../modules/ecr"

  repository_names     = var.ecr_repositories
  image_tag_mutability = "IMMUTABLE"

  tags = {
    Environment = var.environment
    Project     = var.project
  }
}

module "eks" {
  source = "../../modules/eks"

  cluster_name       = "${var.project}-${var.environment}"
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids

  endpoint_public_access  = true
  endpoint_private_access = true
  public_access_cidrs     = var.allowed_cidr_blocks

  app_instance_types = ["m5.large"]
  app_desired_size   = 2
  app_min_size       = 2
  app_max_size       = 6

  enable_spot_nodes = true
  spot_max_size     = 5

  log_retention_days = 30

  tags = {
    Environment = var.environment
    Project     = var.project
  }

  depends_on = [module.vpc]
}
