aws_region         = "us-east-1"
aws_account_id     = "123456789012"  # Replace with actual account ID
environment        = "prod"
project            = "aws-devops-platform"
vpc_cidr           = "10.30.0.0/16"
kubernetes_version = "1.29"

ecr_repositories = [
  "aws-devops-platform/app",
  "aws-devops-platform/api-gateway",
  "aws-devops-platform/worker",
  "aws-devops-platform/notification-service",
  "aws-devops-platform/data-processor"
]

allowed_cidr_blocks = []  # Private cluster — no public API access
