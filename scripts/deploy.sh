#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# AWS DevOps Platform — Deployment Script
# Usage: ./deploy.sh <environment> [image_tag]
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

ENVIRONMENT="${1:-dev}"
IMAGE_TAG="${2:-$(git rev-parse --short HEAD 2>/dev/null || echo 'latest')}"
AWS_REGION="${AWS_REGION:-us-east-1}"
CLUSTER_NAME="aws-devops-platform-${ENVIRONMENT}"
NAMESPACE="app"
HELM_RELEASE="app"

log_info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*"; }

if [[ ! "$ENVIRONMENT" =~ ^(dev|staging|prod)$ ]]; then
  log_error "Invalid environment: '$ENVIRONMENT'. Must be dev, staging, or prod."
  exit 1
fi

if [[ "$ENVIRONMENT" == "prod" ]]; then
  log_warn "⚠️  You are deploying to PRODUCTION!"
  read -rp "Type 'yes' to confirm: " confirm
  [[ "$confirm" == "yes" ]] || { log_error "Cancelled."; exit 1; }
fi

log_info "Starting deployment to: $ENVIRONMENT (tag: $IMAGE_TAG)"

# ── Terraform ─────────────────────────────────────────────
log_info "Running Terraform for $ENVIRONMENT..."
cd "terraform/environments/$ENVIRONMENT"
terraform init -upgrade -reconfigure
terraform plan -out=tfplan -var-file=terraform.tfvars
terraform apply -auto-approve tfplan
cd - > /dev/null

# ── kubeconfig ────────────────────────────────────────────
log_info "Updating kubeconfig for $CLUSTER_NAME..."
aws eks update-kubeconfig \
  --name "$CLUSTER_NAME" \
  --region "$AWS_REGION" \
  --alias "$CLUSTER_NAME"

# ── ECR Login ─────────────────────────────────────────────
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
aws ecr get-login-password --region "$AWS_REGION" | \
  docker login --username AWS --password-stdin "$ECR_REGISTRY"
log_info "✅ Logged in to ECR"

# ── Helm Deploy ───────────────────────────────────────────
log_info "Deploying Helm chart to $ENVIRONMENT..."
helm upgrade --install "$HELM_RELEASE" helm-charts/app/ \
  --namespace "$NAMESPACE" \
  --create-namespace \
  --values helm-charts/app/values.yaml \
  --set "image.repository=${ECR_REGISTRY}/aws-devops-platform/app" \
  --set "image.tag=${IMAGE_TAG}" \
  --set "environment=${ENVIRONMENT}" \
  --atomic \
  --wait \
  --timeout 10m \
  --history-max 10

# ── Verify ────────────────────────────────────────────────
log_info "Verifying deployment..."
kubectl rollout status "deployment/${HELM_RELEASE}" -n "$NAMESPACE" --timeout=5m
kubectl get pods -n "$NAMESPACE" -l "app.kubernetes.io/instance=${HELM_RELEASE}"

log_info "✅ Deployment to $ENVIRONMENT complete (tag: $IMAGE_TAG)"
