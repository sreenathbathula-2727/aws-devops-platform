# Architecture

## Overview

The AWS DevOps Platform is a multi-environment, production-grade infrastructure supporting 80+ containerized microservices at Charles Schwab. It is built on Amazon EKS with Terraform IaC, GitOps via ArgoCD, and a comprehensive DevSecOps CI/CD pipeline.

---

## Network Architecture

```
AWS Account
└── VPC (10.x.0.0/16)
    ├── Public Subnets (3 AZs)
    │   ├── Application Load Balancers (ALB)
    │   ├── NAT Gateways (one per AZ)
    │   └── Bastion Host (optional)
    │
    ├── Private Subnets (3 AZs)
    │   └── EKS Worker Nodes
    │       ├── System Node Group (m5.large, ON_DEMAND, 2-4 nodes)
    │       ├── Application Node Group (m5.xlarge, ON_DEMAND, per-AZ)
    │       └── Spot Node Group (m5.large variants, SPOT, 0-10 nodes)
    │
    └── Data Subnets (3 AZs)
        ├── RDS (Multi-AZ)
        └── ElastiCache
```

---

## EKS Cluster Design

```
EKS Control Plane (AWS Managed)
│   Logs: api, audit, authenticator, controllerManager, scheduler → CloudWatch
│   Encryption: KMS (secrets at rest)
│   OIDC: enabled (for IRSA)
│
└── Worker Nodes
    ├── System Nodes (tainted: CriticalAddonsOnly=true:NoSchedule)
    │   ├── CoreDNS
    │   ├── kube-proxy
    │   ├── VPC CNI
    │   ├── AWS Load Balancer Controller
    │   ├── Cluster Autoscaler (IRSA)
    │   ├── EBS CSI Driver (IRSA)
    │   └── ArgoCD
    │
    └── Application Nodes
        ├── Namespace: app
        ├── Namespace: monitoring
        └── Namespace: ingress-nginx
```

---

## CI/CD Pipeline Flow

```
Developer Push / PR
       │
       ▼
GitHub Actions (CI)
  ├─► Lint & Validate
  │     ├── terraform fmt/validate
  │     ├── tflint
  │     ├── helm lint
  │     └── hadolint (Dockerfile)
  │
  ├─► Security Scan
  │     ├── Trivy (FS + IaC)
  │     ├── Checkov (Terraform policies)
  │     └── Gitleaks (secrets detection)
  │
  ├─► Build & Push → ECR
  │     ├── Multi-stage Docker build (BuildKit)
  │     └── Trivy image scan → GitHub Security
  │
  └─► Unit Tests
        └── pytest --cov (>80% required)

PR Merged to develop
       │
       ▼
GitHub Actions (CD Dev)
  ├─► Terraform Apply (dev)
  ├─► Helm Deploy to dev EKS
  └─► Smoke Tests

PR Merged to main
       │
       ▼
GitHub Actions (CD Prod)
  ├─► Terraform Plan
  ├─► Manual Approval (GitHub Environments)
  ├─► Terraform Apply (prod)
  ├─► Canary 10% → monitor 5min
  ├─► Canary 50% → monitor 10min → approval
  └─► Full Deploy 100%
```

---

## GitOps with ArgoCD

```
Git Repository (source of truth)
       │
       ▼
ArgoCD (watches Git)
  ├── App: app-dev    (automated sync, prune, selfHeal)
  ├── App: app-staging (manual sync)
  └── App: app-prod   (manual sync, sync windows)

ArgoCD Project: devops-platform
  ├── RBAC: dev-deployer, prod-deployer
  └── Sync windows: no prod deploys Fri night → Sunday
```

---

## Security Model

| Layer | Control |
|-------|---------|
| API access | OIDC via GitHub Actions / IAM Roles |
| Node credentials | IRSA — no long-lived keys on nodes |
| Secrets | AWS Secrets Manager + External Secrets Operator |
| Container | Non-root user, read-only FS, no capabilities |
| Network | Default-deny NetworkPolicy, explicit allow |
| IaC | Checkov policy as code on every PR |
| Images | Trivy scan on push; ECR image scanning |
| Audit | CloudTrail + VPC Flow Logs + EKS audit logs |

---

## Observability Stack

```
Application Metrics → Prometheus (ServiceMonitor)
                    → Datadog APM (DogStatsD sidecar)
                    → CloudWatch Container Insights

Logs → CloudWatch Logs (via Fluent Bit DaemonSet)
     → Datadog Log Management

Dashboards → Grafana (40+ dashboards)
           → Datadog (team-specific dashboards)

Alerting → Alertmanager → PagerDuty (critical)
         → Alertmanager → Slack (warning)
         → Datadog Monitors → OpsGenie
```

---

## Cost Optimization

- Spot instances for non-critical workloads (batch, CI jobs)
- Cluster Autoscaler + Karpenter for right-sizing
- VPC Endpoints (S3, ECR) to reduce NAT gateway data transfer costs
- ECR lifecycle policies (expire untagged after 7 days, keep 30 tagged)
- Resource requests/limits enforced via LimitRange
- Cost allocation tags on all resources (`CostCenter`, `Team`, `Environment`)
- **Result: 18% infrastructure cost reduction vs baseline**
