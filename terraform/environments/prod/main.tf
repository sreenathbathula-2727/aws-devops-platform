##############################################################################
# Production Environment — Full HA, Private Cluster, All Security Enabled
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
    bucket         = "aws-devops-platform-tfstate-prod"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "aws-devops-platform-tflock"
    kms_key_id     = "alias/aws-devops-platform-tfstate"
  }
}

provider "aws" {
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.aws_account_id}:role/terraform-deploy-role-prod"
    session_name = "terraform-prod-${formatdate("YYYYMMDDhhmmss", timestamp())}"
  }

  default_tags {
    tags = {
      Environment = "prod"
      Project     = "aws-devops-platform"
      ManagedBy   = "terraform"
      CostCenter  = "engineering"
      Owner       = "sreenath-bathula"
      Compliance  = "sox"
      DataClass   = "confidential"
    }
  }
}

module "vpc" {
  source = "../../modules/vpc"

  name               = "${var.project}-${var.environment}"
  vpc_cidr           = var.vpc_cidr
  cluster_name       = "${var.project}-${var.environment}"
  single_nat_gateway = false  # One NAT per AZ for HA
  enable_flow_logs   = true
  flow_log_retention_days = 365  # 1-year retention for compliance
  enable_vpc_endpoints = true    # Reduce NAT costs + improve security

  tags = {
    Environment = var.environment
    Project     = var.project
  }
}

module "ecr" {
  source = "../../modules/ecr"

  repository_names             = var.ecr_repositories
  image_tag_mutability         = "IMMUTABLE"
  enable_cross_account_access  = false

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

  # Private-only cluster endpoint (all API access via VPN/bastion)
  endpoint_public_access  = false
  endpoint_private_access = true
  public_access_cidrs     = []

  app_instance_types = ["m5.xlarge"]
  app_desired_size   = 5
  app_min_size       = 5
  app_max_size       = 20

  enable_spot_nodes = true
  spot_max_size     = 10

  log_retention_days = 365

  tags = {
    Environment = var.environment
    Project     = var.project
  }

  depends_on = [module.vpc]
}
