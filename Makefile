.DEFAULT_GOAL := help
.PHONY: help lint lint-changed manifest-diff restic s3-sizes

help: ## Shows this overview
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

lint: ## Render all charts and run kubeconform + kube-linter (make lint CHARTS=apps/servarr)
	ci/lint.sh $(CHARTS)

lint-changed: ## Lint only charts changed since origin/main (make lint-changed BASE=main)
	ci/lint.sh --changed $(or $(BASE),origin/main)

manifest-diff: ## Diff rendered charts changed since origin/main (make manifest-diff BASE=main)
	@out=$$(mktemp -d); trap 'rm -rf "$$out"' EXIT; \
		LINT_OUT="$$out" ci/lint.sh --render-only --changed "$(or $(BASE),origin/main)" && \
		LINT_OUT="$$out" ci/manifest-diff.sh "$(or $(BASE),origin/main)"

restic: ## Run restic for a VolSync repository (make restic SERVICE=forgejo ARGS='stats')
	@if [ -z "$(SERVICE)" ]; then echo 'SERVICE is required (e.g. make restic SERVICE=forgejo)' >&2; exit 1; fi
	@AWS_ACCESS_KEY_ID='op://Kubernetes/b2-volsync/ACCESS_KEY_ID' \
		AWS_SECRET_ACCESS_KEY='op://Kubernetes/b2-volsync/ACCESS_SECRET_KEY' \
		RESTIC_PASSWORD='op://Kubernetes/b2-volsync/RESTIC_PASSWORD' \
		S3_ENDPOINT='op://Kubernetes/b2-volsync/S3_ENDPOINT' \
		SERVICE='$(SERVICE)' op run -- sh -c \
		'exec restic -r "s3:$$S3_ENDPOINT/$$SERVICE" "$$@"' -- $(or $(ARGS),stats)

s3-sizes: ## Show stored object sizes by VolSync S3 repository
	@AWS_ACCESS_KEY_ID='op://Kubernetes/b2-volsync/ACCESS_KEY_ID' \
		AWS_SECRET_ACCESS_KEY='op://Kubernetes/b2-volsync/ACCESS_SECRET_KEY' \
		S3_ENDPOINT='op://Kubernetes/b2-volsync/S3_ENDPOINT' \
		op run -- python3 ci/s3-sizes.py
