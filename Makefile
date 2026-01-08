.PHONY: help init validate fmt plan apply destroy clean kubeconfig fresh-cluster check-aws pre-flight test

# Variables
TF_VAR_FILE ?= terraform.tfvars
AWS_REGION ?= eu-west-1
CLUSTER_NAME ?= my-simple-eks-cluster

# Colors for output
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[0;33m
RED := \033[0;31m
NC := \033[0m # No Color

help: ## Show this help message
	@echo "$(BLUE)EKS Terraform Makefile$(NC)"
	@echo ""
	@echo "$(GREEN)Available targets:$(NC)"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}'

check-aws: ## Check AWS CLI configuration
	@echo "$(BLUE)Checking AWS CLI configuration...$(NC)"
	@aws sts get-caller-identity > /dev/null 2>&1 || (echo "$(RED)ERROR: AWS credentials not configured$(NC)" && exit 1)
	@echo "$(GREEN)AWS credentials are valid$(NC)"
	@aws sts get-caller-identity

pre-flight: check-aws ## Run pre-flight checks
	@echo "$(BLUE)Running pre-flight checks...$(NC)"
	@command -v terraform >/dev/null 2>&1 || (echo "$(RED)ERROR: Terraform not installed$(NC)" && exit 1)
	@echo "$(GREEN)Terraform version:$(NC) $$(terraform version -json | grep -o '"version":"[^"]*' | cut -d'"' -f4)"
	@command -v kubectl >/dev/null 2>&1 || echo "$(YELLOW)WARNING: kubectl not installed$(NC)"
	@command -v aws >/dev/null 2>&1 || (echo "$(RED)ERROR: AWS CLI not installed$(NC)" && exit 1)
	@echo "$(GREEN)Pre-flight checks passed!$(NC)"

init: pre-flight ## Initialize Terraform
	@echo "$(BLUE)Initializing Terraform...$(NC)"
	terraform init -upgrade
	@echo "$(GREEN)Terraform initialized successfully$(NC)"

validate: ## Validate Terraform configuration
	@echo "$(BLUE)Validating Terraform configuration...$(NC)"
	terraform validate
	@echo "$(GREEN)Configuration is valid$(NC)"

fmt: ## Format Terraform files
	@echo "$(BLUE)Formatting Terraform files...$(NC)"
	terraform fmt -recursive
	@echo "$(GREEN)Files formatted successfully$(NC)"

plan: init validate ## Create Terraform execution plan
	@echo "$(BLUE)Creating Terraform plan...$(NC)"
	terraform plan -out=tfplan
	@echo "$(GREEN)Plan created successfully. Review above before applying.$(NC)"

apply: ## Apply Terraform changes (with confirmation)
	@echo "$(YELLOW)This will apply changes to your infrastructure.$(NC)"
	@read -p "Are you sure you want to continue? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		echo "$(BLUE)Applying Terraform changes...$(NC)"; \
		terraform apply tfplan; \
		echo "$(GREEN)Infrastructure deployed successfully!$(NC)"; \
		echo "$(BLUE)Configuring kubectl...$(NC)"; \
		make kubeconfig; \
	else \
		echo "$(YELLOW)Apply cancelled$(NC)"; \
	fi

apply-auto: plan ## Apply Terraform changes without confirmation
	@echo "$(BLUE)Applying Terraform changes (auto-approved)...$(NC)"
	terraform apply -auto-approve
	@echo "$(GREEN)Infrastructure deployed successfully!$(NC)"
	@echo "$(BLUE)Configuring kubectl...$(NC)"
	@make kubeconfig

destroy: ## Destroy all Terraform-managed infrastructure
	@echo "$(RED)WARNING: This will destroy all infrastructure!$(NC)"
	@read -p "Type 'destroy' to confirm: " confirmation; \
	if [ "$$confirmation" = "destroy" ]; then \
		echo "$(BLUE)Destroying infrastructure...$(NC)"; \
		terraform destroy; \
		echo "$(GREEN)Infrastructure destroyed$(NC)"; \
	else \
		echo "$(YELLOW)Destroy cancelled$(NC)"; \
	fi

destroy-auto: ## Destroy all infrastructure without confirmation (DANGEROUS)
	@echo "$(RED)Destroying infrastructure (auto-approved)...$(NC)"
	terraform destroy -auto-approve
	@echo "$(GREEN)Infrastructure destroyed$(NC)"

clean: ## Clean up Terraform files and kubectl context
	@echo "$(BLUE)Cleaning up Terraform files...$(NC)"
	rm -rf .terraform/
	rm -f .terraform.lock.hcl
	rm -f tfplan
	rm -f terraform.tfstate.backup
	@echo "$(YELLOW)Note: terraform.tfstate is preserved for safety$(NC)"
	@echo "$(GREEN)Cleanup complete$(NC)"

clean-all: clean ## Clean up everything including state files (DANGEROUS)
	@echo "$(RED)WARNING: This will remove ALL Terraform state files!$(NC)"
	@read -p "Type 'clean-all' to confirm: " confirmation; \
	if [ "$$confirmation" = "clean-all" ]; then \
		rm -f terraform.tfstate*; \
		echo "$(GREEN)All files cleaned$(NC)"; \
	else \
		echo "$(YELLOW)Clean cancelled$(NC)"; \
	fi

kubeconfig: ## Configure kubectl to access the EKS cluster
	@echo "$(BLUE)Configuring kubectl for EKS cluster...$(NC)"
	@CLUSTER_NAME=$$(terraform output -raw cluster_id 2>/dev/null || echo "$(CLUSTER_NAME)"); \
	AWS_REGION=$$(terraform output -raw aws_region 2>/dev/null || echo "$(AWS_REGION)"); \
	aws eks update-kubeconfig --region $$AWS_REGION --name $$CLUSTER_NAME
	@echo "$(GREEN)kubectl configured successfully$(NC)"
	@echo "$(BLUE)Testing connection...$(NC)"
	@kubectl cluster-info || echo "$(YELLOW)Cluster may still be initializing...$(NC)"

test: kubeconfig ## Test cluster connectivity
	@echo "$(BLUE)Testing cluster connectivity...$(NC)"
	@kubectl get nodes
	@kubectl get pods --all-namespaces
	@echo "$(GREEN)Cluster is accessible$(NC)"

fresh-cluster: ## Create a completely fresh cluster (destroys existing)
	@echo "$(RED)========================================$(NC)"
	@echo "$(RED)  FRESH CLUSTER SETUP$(NC)"
	@echo "$(RED)========================================$(NC)"
	@echo "$(YELLOW)This will:$(NC)"
	@echo "  1. Destroy existing infrastructure"
	@echo "  2. Clean up Terraform state and cache"
	@echo "  3. Reinitialize Terraform"
	@echo "  4. Deploy fresh infrastructure"
	@echo ""
	@read -p "Type 'fresh' to continue: " confirmation; \
	if [ "$$confirmation" = "fresh" ]; then \
		echo "$(BLUE)Step 1/5: Destroying existing infrastructure...$(NC)"; \
		terraform destroy -auto-approve || true; \
		echo "$(BLUE)Step 2/5: Cleaning up files...$(NC)"; \
		make clean; \
		echo "$(BLUE)Step 3/5: Reinitializing Terraform...$(NC)"; \
		make init; \
		echo "$(BLUE)Step 4/5: Creating new cluster...$(NC)"; \
		make apply-auto; \
		echo "$(BLUE)Step 5/5: Testing cluster...$(NC)"; \
		sleep 30; \
		make test || echo "$(YELLOW)Cluster may need more time to initialize$(NC)"; \
		echo "$(GREEN)========================================$(NC)"; \
		echo "$(GREEN)  FRESH CLUSTER READY!$(NC)"; \
		echo "$(GREEN)========================================$(NC)"; \
	else \
		echo "$(YELLOW)Fresh cluster setup cancelled$(NC)"; \
	fi

output: ## Show all Terraform outputs
	@echo "$(BLUE)Terraform Outputs:$(NC)"
	@terraform output

state: ## Show Terraform state list
	@echo "$(BLUE)Terraform State:$(NC)"
	@terraform state list

refresh: ## Refresh Terraform state
	@echo "$(BLUE)Refreshing Terraform state...$(NC)"
	terraform refresh
	@echo "$(GREEN)State refreshed$(NC)"

console: ## Open Terraform console for testing expressions
	@echo "$(BLUE)Opening Terraform console (type 'exit' to quit)...$(NC)"
	terraform console

upgrade: ## Upgrade Terraform modules to latest versions
	@echo "$(BLUE)Upgrading Terraform providers and modules...$(NC)"
	terraform init -upgrade
	@echo "$(GREEN)Upgrade complete$(NC)"

graph: ## Generate and open dependency graph
	@echo "$(BLUE)Generating dependency graph...$(NC)"
	terraform graph | dot -Tpng > graph.png
	@echo "$(GREEN)Graph saved to graph.png$(NC)"
	@open graph.png 2>/dev/null || xdg-open graph.png 2>/dev/null || echo "Open graph.png manually"

version: ## Show Terraform and tool versions
	@echo "$(BLUE)Tool Versions:$(NC)"
	@echo "Terraform: $$(terraform version -json | grep -o '"version":"[^"]*' | cut -d'"' -f4)"
	@echo "AWS CLI: $$(aws --version | cut -d' ' -f1)"
	@kubectl version --client --short 2>/dev/null || echo "kubectl: Not installed"
