# Contributing

## Branch Naming Convention

```
feature/JIRA-123-short-description
bugfix/JIRA-456-fix-description
hotfix/JIRA-789-critical-fix
chore/update-terraform-providers
docs/update-architecture-diagram
```

## Commit Convention (Conventional Commits)

```
feat(eks): add spot node group for batch workloads
fix(vpc): correct NAT gateway count for single_nat_gateway=true
docs(arch): update CI/CD flow diagram
chore(deps): upgrade terraform aws provider to 5.30.0
refactor(helm): extract probe configs to _helpers.tpl
```

## Pull Request Process

1. Create a branch from `develop` (never directly from `main`)
2. Make your changes with appropriate test coverage
3. Ensure all CI checks pass (lint, security scan, tests)
4. Request review from at least one team member
5. Squash commits before merging
6. Delete branch after merge

## Code Quality Requirements

- Terraform: `terraform fmt` and `terraform validate` must pass
- Python: `pytest --cov` with >80% coverage
- Helm: `helm lint` must pass with no errors
- No hardcoded secrets (Gitleaks scans every PR)
- All new Terraform resources must have appropriate tags

## Testing

```bash
# Run all linters
make lint

# Run unit tests
cd app && pytest --cov=. --cov-report=term-missing

# Validate Terraform
make validate ENV=dev

# Dry-run Helm deploy
helm install --dry-run --debug app helm-charts/app/
```
