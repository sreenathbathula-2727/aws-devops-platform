variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.29"
}

variable "vpc_id" {
  description = "VPC ID where EKS will be deployed"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for EKS (private subnets recommended)"
  type        = list(string)
}

variable "endpoint_private_access" {
  description = "Enable private API endpoint access"
  type        = bool
  default     = true
}

variable "endpoint_public_access" {
  description = "Enable public API endpoint access"
  type        = bool
  default     = true
}

variable "public_access_cidrs" {
  description = "List of CIDRs that can access the public endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "service_cidr" {
  description = "CIDR for Kubernetes services"
  type        = string
  default     = "172.20.0.0/16"
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 90
}

variable "app_instance_types" {
  description = "EC2 instance types for application node group"
  type        = list(string)
  default     = ["m5.xlarge"]
}

variable "app_desired_size" {
  description = "Desired number of nodes in application node group"
  type        = number
  default     = 3
}

variable "app_min_size" {
  description = "Minimum number of nodes in application node group"
  type        = number
  default     = 1
}

variable "app_max_size" {
  description = "Maximum number of nodes in application node group"
  type        = number
  default     = 10
}

variable "enable_spot_nodes" {
  description = "Enable spot instance node group for non-critical workloads"
  type        = bool
  default     = false
}

variable "spot_max_size" {
  description = "Maximum spot nodes"
  type        = number
  default     = 5
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
