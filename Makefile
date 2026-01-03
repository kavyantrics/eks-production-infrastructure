.PHONY: help terraform-init terraform-validate terraform-plan terraform-apply terraform-destroy \
	kubectl-validate deploy dev-setup security-scan clean

# Default target
help:
	@echo "Available targets:"
	@echo "  make help              - Show this help message"
	@echo "  make terraform-init    - Initialize Terraform for all environments"
	@echo "  make terraform-validate - Validate Terraform configurations"
	@echo "  make terraform-plan    - Plan Terraform changes (requires ENV=dev|staging|prod)"
	@echo "  make terraform-apply   - Apply Terraform changes (requires ENV=dev|staging|prod)"
	@echo "  make kubectl-validate  - Validate Kubernetes manifests"
	@echo "  make deploy            - Deploy application (requires ENV and TAG)"
	@echo "  make dev-setup         - Setup development environment"
	@echo "  make security-scan     - Run security scans"
	@echo "  make clean             - Clean temporary files"

# Terraform targets
terraform-init:
	@echo "Initializing Terraform for all environments..."
	@for env in dev staging prod; do \
		echo "Initializing $$env..."; \
		cd terraform/environments/$$env && terraform init && cd -; \
	done

terraform-validate:
	@echo "Validating Terraform configurations..."
	@for env in dev staging prod; do \
		echo "Validating $$env..."; \
		cd terraform/environments/$$env && terraform init -backend=false && terraform validate && cd -; \
	done
	@echo "Running terraform fmt check..."
	@terraform fmt -check -recursive terraform/

terraform-plan:
	@if [ -z "$(ENV)" ]; then \
		echo "Error: ENV variable is required (dev, staging, or prod)"; \
		exit 1; \
	fi
	@echo "Planning Terraform changes for $(ENV)..."
	@cd terraform/environments/$(ENV) && terraform plan

terraform-apply:
	@if [ -z "$(ENV)" ]; then \
		echo "Error: ENV variable is required (dev, staging, or prod)"; \
		exit 1; \
	fi
	@echo "Applying Terraform changes for $(ENV)..."
	@cd terraform/environments/$(ENV) && terraform apply

terraform-destroy:
	@if [ -z "$(ENV)" ]; then \
		echo "Error: ENV variable is required (dev, staging, or prod)"; \
		exit 1; \
	fi
	@echo "WARNING: This will destroy infrastructure for $(ENV)"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		cd terraform/environments/$(ENV) && terraform destroy; \
	fi

# Kubernetes targets
kubectl-validate:
	@echo "Validating Kubernetes manifests..."
	@for env in dev staging prod; do \
		echo "Validating $$env manifests..."; \
		for file in kubernetes/$$env/*.yaml; do \
			kubectl apply --dry-run=client -f $$file || exit 1; \
		done; \
	done
	@echo "All manifests are valid!"

deploy:
	@if [ -z "$(ENV)" ] || [ -z "$(TAG)" ]; then \
		echo "Error: ENV and TAG variables are required"; \
		echo "Usage: make deploy ENV=dev TAG=v1.0.0"; \
		exit 1; \
	fi
	@echo "Deploying to $(ENV) with tag $(TAG)..."
	@./scripts/deploy-app.sh $(ENV) $(TAG)

# Development setup
dev-setup:
	@echo "Setting up development environment..."
	@echo "Installing pre-commit hooks..."
	@pip install pre-commit || echo "pip not found, skipping pre-commit installation"
	@pre-commit install || echo "pre-commit not installed, skipping"
	@echo "Setting up Jenkins..."
	@cd jenkins && docker-compose up -d || echo "Docker not available, skipping Jenkins setup"
	@echo "Development environment setup complete!"

# Security scanning
security-scan:
	@echo "Running security scans..."
	@echo "Checking for secrets..."
	@if command -v detect-secrets > /dev/null; then \
		detect-secrets scan --baseline .secrets.baseline || true; \
	else \
		echo "detect-secrets not installed, skipping"; \
	fi
	@echo "Security scan complete. Review results above."

# Cleanup
clean:
	@echo "Cleaning temporary files..."
	@find . -type f -name "*.tfplan" -delete
	@find . -type f -name "*.tfstate.backup" -delete
	@find . -type d -name ".terraform" -exec rm -rf {} + 2>/dev/null || true
	@find . -type f -name "*.log" -delete
	@find . -type d -name "reports" -exec rm -rf {} + 2>/dev/null || true
	@echo "Cleanup complete!"

