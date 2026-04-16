##############################################################################
# Dev Environment
##############################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.24"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.12"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    bucket         = "aws-devops-platform-tfstate-dev"
    key            = "dev/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "aws-devops-platform-tflock"
  }
}

provider "aws" {
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.aws_account_id}:role/terraform-deploy-role"
    session_name = "terraform-dev"
  }

  default_tags {
    tags = {
      Environment  = "dev"
      Project      = "aws-devops-platform"
      ManagedBy    = "terraform"
      CostCenter   = "engineering"
      Owner        = "sreenath-bathula"
    }
  }
}

##############################################################################
# VPC
##############################################################################
module "vpc" {
  source = "../../modules/vpc"

  name               = "${var.project}-${var.environment}"
  vpc_cidr           = var.vpc_cidr
  cluster_name       = "${var.project}-${var.environment}"
  single_nat_gateway = true  # Cost saving for dev
  enable_flow_logs   = true
  flow_log_retention_days = 7  # Short retention for dev

  tags = {
    Environment = var.environment
    Project     = var.project
  }
}

##############################################################################
# ECR Repositories
##############################################################################
module "ecr" {
  source = "../../modules/ecr"

  repository_names = var.ecr_repositories
  image_tag_mutability = "MUTABLE"  # Mutable for dev (allows overwriting tags)
  force_delete     = true

  tags = {
    Environment = var.environment
    Project     = var.project
  }
}

##############################################################################
# EKS Cluster
##############################################################################
module "eks" {
  source = "../../modules/eks"

  cluster_name       = "${var.project}-${var.environment}"
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids

  endpoint_public_access  = true
  endpoint_private_access = true
  public_access_cidrs     = var.allowed_cidr_blocks

  app_instance_types = ["t3.medium"]
  app_desired_size   = 2
  app_min_size       = 1
  app_max_size       = 4

  enable_spot_nodes = false

  log_retention_days = 7

  tags = {
    Environment = var.environment
    Project     = var.project
  }

  depends_on = [module.vpc]
}
