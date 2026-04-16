# Getting Started

## Prerequisites

Install the following tools before proceeding:

```bash
# macOS (Homebrew)
brew install awscli terraform kubectl helm argocd git jq

# Verify versions
aws --version      # >= 2.x
terraform version  # >= 1.6.0
kubectl version    # >= 1.29
helm version       # >= 3.13
```

## Step 1 — AWS Setup

```bash
# Configure AWS credentials
aws configure
# AWS Access Key ID: <your-key>
# AWS Secret Access Key: <your-secret>
# Default region: us-east-1
# Default output format: json

# Verify
aws sts get-caller-identity
```

## Step 2 — Clone Repository

```bash
git clone https://github.com/SreenathBathula/aws-devops-platform.git
cd aws-devops-platform
```

## Step 3 — Run Setup Script

```bash
chmod +x scripts/setup-local.sh
./scripts/setup-local.sh
```

## Step 4 — Deploy Dev Infrastructure

```bash
# Update account ID in terraform.tfvars
sed -i 's/123456789012/YOUR_ACCOUNT_ID/g' terraform/environments/dev/terraform.tfvars

# Deploy
make deploy-dev
```

This will:
1. Create VPC with public/private subnets across 3 AZs
2. Provision EKS cluster with managed node groups
3. Create ECR repositories
4. Update your kubeconfig
5. Deploy the Helm chart to the dev cluster

## Step 5 — Verify Deployment

```bash
# Check nodes
kubectl get nodes

# Check pods
kubectl get pods -n app

# Check services
kubectl get svc -n app

# Port-forward to test locally
kubectl port-forward svc/app 8080:80 -n app
curl http://localhost:8080/health
```

## Step 6 — Install ArgoCD (Optional)

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for ArgoCD to be ready
kubectl wait --for=condition=available deployment/argocd-server -n argocd --timeout=120s

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Port-forward ArgoCD UI
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Apply ArgoCD configurations
kubectl apply -f argocd/projects/devops-platform.yaml
kubectl apply -f argocd/applications/app-dev.yaml
```

## Step 7 — Configure CI/CD

Set the following GitHub repository secrets:
- `AWS_ACCOUNT_ID` — your AWS account ID
- `SLACK_BOT_TOKEN` — Slack bot token for notifications
- `SLACK_DEVOPS_CHANNEL` — Slack channel ID for dev notifications
- `SLACK_PROD_CHANNEL` — Slack channel ID for prod notifications

Set up GitHub Environments:
- `production` — require approval from senior DevOps team
- `production-canary-50` — require approval for 50% canary step

## Troubleshooting

See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for common issues.
