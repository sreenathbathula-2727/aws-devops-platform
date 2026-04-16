# Troubleshooting Guide

## EKS / Kubernetes Issues

### Node Not Ready

```bash
# Check node conditions
kubectl describe node <node-name> | grep -A 20 Conditions

# Common causes:
# 1. VPC CNI issue — restart the pod
kubectl rollout restart daemonset/aws-node -n kube-system

# 2. Disk pressure — check disk usage
kubectl get node <node-name> -o json | jq '.status.conditions[] | select(.type=="DiskPressure")'

# 3. Node cordoned — uncordon it
kubectl uncordon <node-name>
```

### Pod in CrashLoopBackOff

```bash
# Get logs from crashed pod
kubectl logs <pod-name> -n app --previous

# Describe pod for events
kubectl describe pod <pod-name> -n app

# Common fixes:
# - Check readiness probe path (/health/ready)
# - Check environment variables
# - Check IAM role annotations on ServiceAccount
kubectl get serviceaccount app -n app -o yaml
```

### Pod Stuck in Pending

```bash
kubectl describe pod <pod-name> -n app | grep -A 5 Events

# Common causes:
# 1. Insufficient resources — check node capacity
kubectl describe node | grep -A 5 "Allocated resources"

# 2. Node selector mismatch — check labels
kubectl get nodes --show-labels

# 3. Taint/toleration mismatch
kubectl describe node | grep Taints
```

### EKS API Server Connection Refused

```bash
# For private clusters — ensure VPN is connected
# Update kubeconfig
aws eks update-kubeconfig --name aws-devops-platform-prod --region us-east-1

# Check if private endpoint is accessible
curl -k https://<cluster-endpoint>/healthz
```

---

## Terraform Issues

### State Lock

```bash
# Check who holds the lock
aws dynamodb get-item \
  --table-name aws-devops-platform-tflock \
  --key '{"LockID": {"S": "aws-devops-platform-tfstate-dev/dev/terraform.tfstate"}}' \
  --region us-east-1

# Force-unlock (use with caution!)
terraform force-unlock <lock-id>
```

### Error: Resource Already Exists

```bash
# Import existing resource into state
terraform import module.eks.aws_eks_cluster.main aws-devops-platform-dev

# Or remove from state if you want to re-create
terraform state rm module.eks.aws_eks_cluster.main
```

### Terraform Plan Shows No Changes But Apply Fails

```bash
# Refresh state first
terraform apply -refresh-only

# Check provider version conflicts
terraform version
terraform providers
```

---

## ECR Authentication Failures

```bash
# Re-authenticate to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin \
  $(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com

# Check repository exists
aws ecr describe-repositories --repository-names aws-devops-platform/app

# Check IAM permissions
aws iam simulate-principal-policy \
  --policy-source-arn $(aws sts get-caller-identity --query Arn --output text) \
  --action-names ecr:GetAuthorizationToken
```

---

## Helm Issues

### Helm Release Stuck in "pending-upgrade"

```bash
# Check release history
helm history app -n app

# Rollback to last good version
helm rollback app 1 -n app

# Force reset release state (dangerous)
kubectl delete secret -n app -l owner=helm,name=app
```

### Values Not Applied After helm upgrade

```bash
# Check effective values
helm get values app -n app

# Diff current vs new values
helm diff upgrade app helm-charts/app/ --values helm-charts/app/values.yaml
```

---

## CI/CD Issues

### GitHub Actions OIDC Auth Fails

Check that the IAM role trust policy matches:
```json
{
  "Condition": {
    "StringEquals": {
      "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
    },
    "StringLike": {
      "token.actions.githubusercontent.com:sub": "repo:SreenathBathula/aws-devops-platform:*"
    }
  }
}
```

### ArgoCD Sync Stuck

```bash
# Check sync status
argocd app get app-dev

# Force sync
argocd app sync app-dev --force

# Hard refresh (ignores cache)
argocd app get app-dev --hard-refresh
```
