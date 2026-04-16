SHELL := /bin/bash
.PHONY: all init plan apply destroy lint validate helm-lint docker-build docker-push deploy-dev deploy-staging deploy-prod clean help

ENV         ?= dev
AWS_REGION  ?= us-east-1
CLUSTER     ?= aws-devops-platform-$(ENV)
ECR_REPO    ?= $(AWS_ACCOUNT_ID).dkr.ecr.$(AWS_REGION).amazonaws.com/aws-devops-platform/app
IMAGE_TAG   ?= $(shell git rev-parse --short HEAD)
HELM_RELEASE ?= app

RED    := \033[0;31m
GREEN  := \033[0;32m
YELLOW := \033[0;33m
NC     := \033[0m

## help: Show this help message
help:
	@echo "Usage: make [target] [ENV=dev|staging|prod]"
	@sed -n 's/^## //p' $(MAKEFILE_LIST) | column -t -s ':'

## init: Initialize Terraform for the specified environment
init:
	@echo -e "$(GREEN)Initializing Terraform for environment: $(ENV)$(NC)"
	cd terraform/environments/$(ENV) && terraform init -upgrade

## plan: Run Terraform plan
plan: init
	@echo -e "$(GREEN)Running Terraform plan for: $(ENV)$(NC)"
	cd terraform/environments/$(ENV) && terraform plan -out=tfplan -var-file=terraform.tfvars

## apply: Apply Terraform changes
apply: plan
	@echo -e "$(YELLOW)Applying Terraform changes for: $(ENV)$(NC)"
	cd terraform/environments/$(ENV) && terraform apply tfplan

## destroy: Destroy Terraform-managed infrastructure
destroy:
	@echo -e "$(RED)WARNING: Destroying infrastructure for: $(ENV)$(NC)"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ]
	cd terraform/environments/$(ENV) && terraform destroy -var-file=terraform.tfvars

## lint: Run all linters (Terraform, Helm, YAML, Dockerfile)
lint: tf-lint helm-lint yaml-lint docker-lint

## tf-lint: Lint Terraform code
tf-lint:
	@echo -e "$(GREEN)Linting Terraform...$(NC)"
	terraform fmt -recursive -check terraform/
	tflint --recursive terraform/

## validate: Validate Terraform configuration
validate:
	@echo -e "$(GREEN)Validating Terraform...$(NC)"
	cd terraform/environments/$(ENV) && terraform init -backend=false && terraform validate

## helm-lint: Lint Helm charts
helm-lint:
	@echo -e "$(GREEN)Linting Helm charts...$(NC)"
	helm lint helm-charts/app/ --values helm-charts/app/values.yaml
	helm template app helm-charts/app/ --values helm-charts/app/values.yaml | kubectl apply --dry-run=client -f -

## yaml-lint: Lint YAML files
yaml-lint:
	@echo -e "$(GREEN)Linting YAML...$(NC)"
	yamllint -d relaxed .github/workflows/ kubernetes/ argocd/ monitoring/ 2>/dev/null || true

## docker-lint: Lint Dockerfiles
docker-lint:
	@echo -e "$(GREEN)Linting Dockerfiles...$(NC)"
	find . -name "Dockerfile*" -exec hadolint {} \;

## docker-build: Build Docker image
docker-build:
	@echo -e "$(GREEN)Building Docker image: $(ECR_REPO):$(IMAGE_TAG)$(NC)"
	DOCKER_BUILDKIT=1 docker build \
		--platform linux/amd64 \
		--build-arg BUILD_DATE=$(shell date -u +%Y-%m-%dT%H:%M:%SZ) \
		--build-arg GIT_COMMIT=$(IMAGE_TAG) \
		-t $(ECR_REPO):$(IMAGE_TAG) \
		-t $(ECR_REPO):latest \
		app/

## docker-push: Push Docker image to ECR
docker-push: docker-build
	@echo -e "$(GREEN)Pushing to ECR...$(NC)"
	aws ecr get-login-password --region $(AWS_REGION) | \
		docker login --username AWS --password-stdin $(AWS_ACCOUNT_ID).dkr.ecr.$(AWS_REGION).amazonaws.com
	docker push $(ECR_REPO):$(IMAGE_TAG)
	docker push $(ECR_REPO):latest

## kubeconfig: Update kubeconfig for EKS cluster
kubeconfig:
	aws eks update-kubeconfig --name $(CLUSTER) --region $(AWS_REGION)

## deploy-dev: Deploy to dev environment
deploy-dev:
	$(MAKE) apply ENV=dev
	$(MAKE) kubeconfig ENV=dev
	helm upgrade --install $(HELM_RELEASE) helm-charts/app/ \
		--namespace app \
		--create-namespace \
		--values helm-charts/app/values.yaml \
		--values helm-charts/app/values-dev.yaml \
		--set image.tag=$(IMAGE_TAG) \
		--wait --timeout 5m

## deploy-staging: Deploy to staging environment
deploy-staging:
	$(MAKE) apply ENV=staging
	$(MAKE) kubeconfig ENV=staging
	helm upgrade --install $(HELM_RELEASE) helm-charts/app/ \
		--namespace app \
		--create-namespace \
		--values helm-charts/app/values.yaml \
		--values helm-charts/app/values-staging.yaml \
		--set image.tag=$(IMAGE_TAG) \
		--wait --timeout 10m

## deploy-prod: Deploy to production (canary)
deploy-prod:
	$(MAKE) apply ENV=prod
	$(MAKE) kubeconfig ENV=prod
	@echo -e "$(YELLOW)Starting canary deployment (10%)...$(NC)"
	helm upgrade --install $(HELM_RELEASE) helm-charts/app/ \
		--namespace app \
		--create-namespace \
		--values helm-charts/app/values.yaml \
		--values helm-charts/app/values-prod.yaml \
		--set image.tag=$(IMAGE_TAG) \
		--set canary.enabled=true \
		--set canary.weight=10 \
		--wait --timeout 10m

## security-scan: Run security scans
security-scan:
	@echo -e "$(GREEN)Running security scans...$(NC)"
	trivy fs --exit-code 1 --severity HIGH,CRITICAL .
	checkov -d terraform/ --framework terraform --compact
	gitleaks detect --source . --verbose

## clean: Clean up local artifacts
clean:
	@echo -e "$(GREEN)Cleaning up...$(NC)"
	find terraform/ -name ".terraform" -type d -exec rm -rf {} + 2>/dev/null || true
	find terraform/ -name "*.tfplan" -delete 2>/dev/null || true
	find terraform/ -name "tfplan" -delete 2>/dev/null || true
	find . -name "*.tgz" -delete 2>/dev/null || true
	docker system prune -f 2>/dev/null || true
