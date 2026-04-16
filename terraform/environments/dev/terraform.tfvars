aws_region         = "us-east-1"
aws_account_id     = "123456789012"  # Replace with actual account ID
environment        = "dev"
project            = "aws-devops-platform"
vpc_cidr           = "10.10.0.0/16"
kubernetes_version = "1.29"

ecr_repositories = [
  "aws-devops-platform/app",
  "aws-devops-platform/api-gateway",
  "aws-devops-platform/worker",
  "aws-devops-platform/notification-service"
]

allowed_cidr_blocks = ["10.0.0.0/8", "172.16.0.0/12"]
