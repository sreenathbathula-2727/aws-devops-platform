#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# AWS DevOps Platform — Local Setup Script
# Validates prerequisites and configures local environment
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

CLUSTER_NAME="${CLUSTER_NAME:-aws-devops-platform-dev}"
AWS_REGION="${AWS_REGION:-us-east-1}"
NAMESPACE="${NAMESPACE:-app}"

log_info()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $*"; }
log_section() { echo -e "\n${BLUE}━━━ $* ━━━${NC}"; }

check_command() {
  local cmd=$1
  local min_version=${2:-""}
  if command -v "$cmd" &>/dev/null; then
    local ver
    ver=$("$cmd" --version 2>&1 | head -1)
    log_info "✅ $cmd found: $ver"
  else
    log_error "❌ $cmd not found. Please install it."
    return 1
  fi
}

# ============================================================
log_section "Checking Prerequisites"
# ============================================================
MISSING=0

check_command "aws"        || MISSING=$((MISSING+1))
check_command "kubectl"    || MISSING=$((MISSING+1))
check_command "terraform"  || MISSING=$((MISSING+1))
check_command "helm"       || MISSING=$((MISSING+1))
check_command "docker"     || MISSING=$((MISSING+1))

# Optional tools
for tool in argocd jq yq; do
  if command -v "$tool" &>/dev/null; then
    log_info "✅ $tool found"
  else
    log_warn "⚠️  $tool not found (optional)"
  fi
done

if [[ $MISSING -gt 0 ]]; then
  log_error "Missing $MISSING required tool(s). Please install them and re-run."
  exit 1
fi

# ============================================================
log_section "Checking AWS Credentials"
# ============================================================
if aws sts get-caller-identity &>/dev/null; then
  ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
  USER_ARN=$(aws sts get-caller-identity --query Arn --output text)
  log_info "✅ AWS authenticated"
  log_info "   Account: $ACCOUNT_ID"
  log_info "   Identity: $USER_ARN"
else
  log_error "AWS credentials not configured. Run 'aws configure' or set AWS_PROFILE."
  exit 1
fi

# ============================================================
log_section "Configuring kubectl for EKS"
# ============================================================
if aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" &>/dev/null; then
  log_info "Updating kubeconfig for cluster: $CLUSTER_NAME"
  aws eks update-kubeconfig \
    --name "$CLUSTER_NAME" \
    --region "$AWS_REGION" \
    --alias "$CLUSTER_NAME"
  log_info "✅ kubeconfig updated"

  # Verify connectivity
  if kubectl cluster-info &>/dev/null; then
    log_info "✅ kubectl can reach cluster"
    kubectl get nodes --no-headers | while read -r line; do
      log_info "   Node: $line"
    done
  else
    log_warn "Cannot reach cluster API. Is the VPN connected?"
  fi
else
  log_warn "Cluster '$CLUSTER_NAME' not found. Skipping kubeconfig update."
  log_warn "Deploy infrastructure first: make deploy-dev"
fi

# ============================================================
log_section "Setting up Helm Repos"
# ============================================================
helm repo add stable https://charts.helm.sh/stable 2>/dev/null || true
helm repo add bitnami https://charts.bitnami.com/bitnami 2>/dev/null || true
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
helm repo add eks https://aws.github.io/eks-charts 2>/dev/null || true
helm repo add argo https://argoproj.github.io/argo-helm 2>/dev/null || true
helm repo update
log_info "✅ Helm repos configured"

# ============================================================
log_section "Checking Namespace"
# ============================================================
if kubectl get namespace "$NAMESPACE" &>/dev/null; then
  log_info "✅ Namespace '$NAMESPACE' exists"
else
  log_info "Creating namespace '$NAMESPACE'..."
  kubectl create namespace "$NAMESPACE"
  kubectl label namespace "$NAMESPACE" \
    environment=dev \
    managed-by=setup-script \
    --overwrite
fi

# ============================================================
log_section "Setup Complete"
# ============================================================
echo ""
echo -e "${GREEN}✅ Local environment setup complete!${NC}"
echo ""
echo "Next steps:"
echo "  1. Deploy infrastructure:    make deploy-dev"
echo "  2. Deploy application:       make deploy-dev ENV=dev"
echo "  3. Check pods:               kubectl get pods -n $NAMESPACE"
echo "  4. Access ArgoCD UI:         kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo ""
