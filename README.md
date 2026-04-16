# Production-Grade AWS DevOps Platform

> **Terraform IaC · EKS · Helm · ArgoCD GitOps · GitHub Actions CI/CD · Canary Deployments · DevSecOps**

[![Terraform](https://img.shields.io/badge/Terraform-1.6+-623CE4?logo=terraform)](https://www.terraform.io/)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-1.29-326CE5?logo=kubernetes)](https://kubernetes.io/)
[![AWS](https://img.shields.io/badge/AWS-EKS-FF9900?logo=amazonaws)](https://aws.amazon.com/)
[![Helm](https://img.shields.io/badge/Helm-3.13-0F1689?logo=helm)](https://helm.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Overview

A production-grade AWS DevOps platform supporting **80+ containerized applications** across **15 EKS clusters** in Dev, QA, Staging, and Production environments. Built at enterprise scale for Charles Schwab's cloud-native transformation initiative.

### Key Metrics

| Metric | Before | After |
|--------|--------|-------|
| Deployment cycle time | 4 hours | 25 minutes |
| Monthly deployments | N/A | 200+ |
| Docker image build time | baseline | 50% faster (multi-stage) |
| Production uptime | ~99.5% | **99.95%** |
| Infrastructure cost | baseline | **18% reduction** |
| Container images managed | N/A | 300+ in ECR |

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     GitHub / Source Control                      │
│              (PR → CI Pipeline → Merge → CD Pipeline)           │
└──────────────────────────┬──────────────────────────────────────┘
                           │
                  GitHub Actions CI/CD
                           │
          ┌────────────────┼────────────────┐
          │                │                │
     Build & Test    Security Scan    Terraform Plan
    (Docker, pytest) (Trivy/Checkov)  (PR comment)
          │
          ▼
    Amazon ECR
    (300+ images)
          │
          ▼
    ArgoCD (GitOps)
    ┌─────┴──────────────────────┐
    │                            │
  Dev EKS                   Prod EKS
  (t3.medium)               (m5.xlarge)
  2-4 nodes                 5-20 nodes
                                 │
                       Canary → 10% → 50% → 100%

VPC per environment
├── Public Subnets (ALB, NAT)
├── Private Subnets (EKS nodes)
└── Data Subnets (RDS, ElastiCache)

Monitoring: Datadog APM + Prometheus + Grafana + CloudWatch
```

---

## Directory Structure

```
aws-devops-platform/
├── .github/
│   └── workflows/
│       ├── ci.yaml                  # Pull request CI
│       ├── cd-dev.yaml              # Deploy to Dev
│       ├── cd-prod.yaml             # Deploy to Production (canary)
│       ├── terraform.yaml           # Terraform plan on PR
│       └── scheduled-security.yaml  # Weekly security scans
├── terraform/
│   ├── modules/
│   │   ├── vpc/                     # VPC, subnets, NAT, flow logs
│   │   ├── eks/                     # EKS cluster, node groups, IRSA
│   │   └── ecr/                     # Container registry
│   └── environments/
│       ├── dev/
│       ├── staging/
│       └── prod/
├── helm-charts/
│   └── app/                         # Standardized microservice chart
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
├── kubernetes/
│   ├── base/                        # Kustomize base
│   └── overlays/                    # Per-environment patches
│       ├── dev/
│       ├── staging/
│       └── prod/
├── argocd/
│   ├── applications/                # ArgoCD Application CRDs
│   └── projects/                    # RBAC and project scoping
├── scripts/
│   ├── setup-local.sh
│   ├── deploy.sh
│   └── cleanup.sh
└── docs/
    ├── ARCHITECTURE.md
    ├── GETTING-STARTED.md
    └── TROUBLESHOOTING.md
```

---

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| AWS CLI | 2.x | `brew install awscli` |
| Terraform | 1.6+ | `brew install terraform` |
| kubectl | 1.29+ | `brew install kubectl` |
| Helm | 3.13+ | `brew install helm` |
| ArgoCD CLI | 2.9+ | `brew install argocd` |
| Docker | 24+ | [Docker Desktop](https://docker.com) |

---

## Quick Start

```bash
# 1. Clone and configure AWS credentials
git clone https://github.com/SreenathBathula/aws-devops-platform.git
cd aws-devops-platform

# 2. Run setup script (checks prerequisites, configures tools)
chmod +x scripts/setup-local.sh && ./scripts/setup-local.sh

# 3. Deploy dev environment
./scripts/deploy.sh dev

# 4. Verify cluster
kubectl get nodes
kubectl get pods -A
```

---

## CI/CD Pipeline

```
PR Opened
    │
    ├─► Lint & Validate
    │     ├── Dockerfile (Hadolint)
    │     ├── Terraform fmt/validate/tflint
    │     ├── Helm chart lint
    │     └── YAML validation
    │
    ├─► Security Scan
    │     ├── Trivy (filesystem + IaC)
    │     ├── Checkov (Terraform policies)
    │     └── Gitleaks (secrets detection)
    │
    ├─► Build & Push (ECR)
    │     ├── Multi-stage Docker build
    │     └── Trivy image scan → SARIF
    │
    └─► Unit Tests
          └── pytest --cov (>80% required)

PR Merged to develop → Deploy Dev (auto)
PR Merged to main   → Deploy Prod (canary: 10% → 50% → 100%)
```

---

## Security

- **SAST**: SonarQube quality gates (90%+ code coverage across 45 repos)
- **Container scanning**: Trivy on every image push to ECR
- **IaC scanning**: Checkov on every Terraform change
- **Secrets detection**: Gitleaks + AWS Secrets Manager (no hardcoded secrets)
- **IRSA**: IAM Roles for Service Accounts (no long-lived credentials on nodes)
- **Pod Security**: Non-root, read-only filesystem, all capabilities dropped
- **Network Policies**: Deny-all default, explicit allow rules per service

---

## Tech Stack

| Category | Tools |
|----------|-------|
| Cloud | AWS (EKS, EC2, VPC, IAM, S3, ECR, CloudFormation, Lambda, CloudWatch) |
| IaC | Terraform 1.6+, Ansible |
| Container Orchestration | Kubernetes (EKS), Helm, Kustomize, ArgoCD |
| CI/CD | GitHub Actions, Jenkins |
| Security | SonarQube, Trivy, Checkov, Gitleaks, AWS Security Hub |
| Observability | Datadog APM, Prometheus, Grafana, CloudWatch |
| Languages | Python, Bash, Groovy (Jenkins) |

---

## License

MIT License — see [LICENSE](LICENSE)

**Author**: Sreenath Bathula | [LinkedIn](https://linkedin.com/in/sreenathbathula) | [GitHub](https://github.com/SreenathBathula)
