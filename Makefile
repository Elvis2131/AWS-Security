# CIS AWS Foundations Benchmark v7.1.0 - developer tasks.
# `make help` lists every target.

SHELL       := /bin/bash
BUILD       := .build
EXAMPLE     ?= complete
MODULE_DIRS := $(filter-out modules/_shared/,$(wildcard modules/*/))
PYTHON      ?= python3

.DEFAULT_GOAL := help
.PHONY: help init sync fmt fmt-check validate lint contract unit scan scan-checkov scan-trivy docs docs-check plan bdd test test-all release clean

help: ## List the available targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  %-12s %s\n", $$1, $$2}'

init: ## Initialise Terraform and tflint (no backend)
	terraform init -backend=false -input=false
	tflint --init

sync: ## Copy modules/_shared into every module that uses it
	$(PYTHON) scripts/sync_shared.py

fmt: ## Format every Terraform file
	terraform fmt -recursive

fmt-check: ## Fail if any Terraform file is not formatted
	terraform fmt -recursive -check -diff

validate: ## Validate the configuration against the provider schema
	terraform validate

lint: ## Lint the root module and every child module with tflint
	@for dir in . $(MODULE_DIRS); do \
		echo "tflint $$dir"; \
		(cd $$dir && tflint --config "$(CURDIR)/.tflint.hcl") || exit 1; \
	done

contract: ## Check that controls.yaml, modules, shared copies and tests agree
	$(PYTHON) scripts/check_catalog.py

unit: ## Run the unit tests (mocked provider, no AWS access)
	terraform test

scan: scan-checkov scan-trivy ## Static security analysis with checkov and trivy

scan-checkov: ## Scan for misconfigurations with checkov
	checkov -d . --config-file .checkov.yaml

scan-trivy: ## Scan for HIGH and CRITICAL misconfigurations with trivy
	trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL --skip-dirs $(BUILD) --skip-dirs .terraform --skip-dirs examples .

docs: ## Regenerate docs/CONTROLS.md and the module READMEs
	$(PYTHON) scripts/gen_docs.py
	@command -v terraform-docs > /dev/null || { echo "terraform-docs is not installed"; exit 1; }
	@for dir in . $(MODULE_DIRS); do terraform-docs -c .terraform-docs.yml $$dir > /dev/null || exit 1; done
	@echo "READMEs updated."

docs-check: ## Fail if the generated docs are out of date
	$(PYTHON) scripts/gen_docs.py --check
	@command -v terraform-docs > /dev/null || { echo "terraform-docs is not installed"; exit 1; }
	@for dir in . $(MODULE_DIRS); do terraform-docs -c .terraform-docs.yml --output-check $$dir > /dev/null || { echo "$$dir/README.md is out of date (run make docs)"; exit 1; }; done

plan: ## Plan an example (EXAMPLE=minimal|complete). Read-only, needs AWS credentials
	@mkdir -p $(BUILD)
	terraform -chdir=examples/$(EXAMPLE) init -backend=false -input=false > /dev/null
	terraform -chdir=examples/$(EXAMPLE) plan -input=false -lock=false -refresh=false -out=$(CURDIR)/$(BUILD)/$(EXAMPLE).tfplan
	terraform -chdir=examples/$(EXAMPLE) show -json $(CURDIR)/$(BUILD)/$(EXAMPLE).tfplan > $(BUILD)/$(EXAMPLE).plan.json

bdd: plan ## Run the BDD scenarios against the plan of the complete example
	@terraform-compliance -f tests/bdd/features -p $(BUILD)/$(EXAMPLE).plan.json --no-ansi | tee $(BUILD)/bdd.log | tail -n 4
	@! grep -qE 'failed|skipped' <(tail -n 4 $(BUILD)/bdd.log) || { echo "BDD scenarios failed or were skipped: see $(BUILD)/bdd.log"; exit 1; }

test: fmt-check validate lint contract unit scan docs-check ## Everything that runs without AWS credentials

test-all: test bdd ## The full suite, including the plan-based BDD scenarios

release: ## Tag a release, e.g. make release VERSION=1.2.0 (then push the tag)
	@[[ "$(VERSION)" =~ ^[0-9]+\.[0-9]+\.[0-9]+$$ ]] || { echo "Usage: make release VERSION=1.2.0"; exit 1; }
	@grep -q "^## \[$(VERSION)\]" CHANGELOG.md || { echo "CHANGELOG.md has no entry for $(VERSION)"; exit 1; }
	@[ -z "$$(git status --porcelain)" ] || { echo "Commit your changes before tagging a release"; exit 1; }
	git tag -a v$(VERSION) -m "v$(VERSION)"
	@echo "Tagged v$(VERSION). Publish it with: git push origin v$(VERSION)"

clean: ## Remove build artefacts
	rm -rf $(BUILD)
