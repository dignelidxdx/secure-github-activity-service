.PHONY: help fmt fmt-check test vet check terraform-fmt terraform-validate

help: ## Show available commands
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z0-9_-]+:.*##/ {printf "%-20s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

fmt: ## Format Go source files
	gofmt -w $$(find . -name '*.go' -not -path './.git/*')

fmt-check: ## Fail if Go files are not formatted
	@test -z "$$(gofmt -l $$(find . -name '*.go' -not -path './.git/*'))"

test: ## Run Go tests
	go test ./...

vet: ## Run Go static analysis
	go vet ./...

check: fmt-check test vet ## Run all local Go checks

terraform-fmt: ## Check Terraform formatting when Terraform files exist
	@if find infra -name '*.tf' -print -quit | grep -q .; then terraform -chdir=infra fmt -check -recursive; else echo "No Terraform files yet; skipping."; fi

terraform-validate: ## Validate Terraform configuration when present
	@if find infra -name '*.tf' -print -quit | grep -q .; then terraform -chdir=infra init -backend=false -input=false && terraform -chdir=infra validate; else echo "No Terraform files yet; skipping."; fi
