PYTHON ?= python3

.PHONY: check install-dev test-links test-markdown-lint help

check: test-markdown-lint test-links  ## Run all checks (default)

.DEFAULT_GOAL := check

help:  ## Show available targets
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-32s\033[0m %s\n", $$1, $$2}'

install-dev:  ## Install development dependencies
	$(PYTHON) -m pip install --quiet 'pymarkdownlnt>=0.9.37,<1.0'

test-markdown-lint: install-dev  ## Lint markdown files
	$(PYTHON) -m pymarkdown --set 'plugins.md010.code_blocks=$$!False' --set 'extensions.front-matter.enabled=$$!True' --disable-rules MD013,MD024,MD031,MD033,MD036 scan --recurse --respect-gitignore .

test-links:  ## Validate local markdown links and anchors
	$(PYTHON) scripts/check-links.py
