#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

ENVIRONMENT="${1:-dev}"
CLUSTER_NAME="aws-devops-platform-${ENVIRONMENT}"
NAMESPACE="app"
HELM_RELEASE="app"
AWS_REGION="${AWS_REGION:-us-east-1}"

echo -e "${RED}⚠️  WARNING: This will destroy the $ENVIRONMENT environment!${NC}"
read -rp "Type the environment name to confirm ($ENVIRONMENT): " confirm
[[ "$confirm" == "$ENVIRONMENT" ]] || { echo "Cancelled."; exit 1; }

# Remove Helm releases
echo -e "${GREEN}Removing Helm releases...${NC}"
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$AWS_REGION" 2>/dev/null || true
helm uninstall "$HELM_RELEASE" -n "$NAMESPACE" 2>/dev/null || true
helm uninstall "${HELM_RELEASE}-canary" -n "$NAMESPACE" 2>/dev/null || true

# Destroy Terraform
echo -e "${GREEN}Destroying Terraform infrastructure...${NC}"
cd "terraform/environments/$ENVIRONMENT"
terraform init -reconfigure
terraform destroy -auto-approve -var-file=terraform.tfvars
cd - > /dev/null

echo -e "${GREEN}✅ Cleanup complete for $ENVIRONMENT${NC}"
