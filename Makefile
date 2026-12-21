.PHONY: help fmt fmt-check test vet check lambda-build terraform-fmt terraform-validate

help: ## Show available commands
	@echo Available commands:
	@echo   make fmt                 Format Go source files
	@echo   make fmt-check           Check Go formatting
	@echo   make test                Run Go tests
	@echo   make vet                 Run Go static analysis
	@echo   make check               Run local Go checks
	@echo   make lambda-build        Build Linux/arm64 Lambda packages
	@echo   make terraform-fmt       Check Terraform formatting
	@echo   make terraform-validate  Validate Terraform configuration

fmt: ## Format Go source files
	go fmt ./...

fmt-check: ## Fail if Go files are not formatted
	powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check-gofmt.ps1

test: ## Run Go tests
	go test ./...

vet: ## Run Go static analysis
	go vet ./...

check: fmt-check test vet ## Run local Go checks

lambda-build: ## Build Linux/arm64 Lambda zip artifacts
	powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build-lambdas.ps1

terraform-fmt: ## Check Terraform formatting when Terraform files exist
	terraform fmt -check -recursive infra

terraform-validate: ## Validate Terraform configuration when present
	terraform -chdir=infra/environments/dev init -backend=false -input=false
	terraform -chdir=infra/environments/dev validate
