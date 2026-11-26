#!/usr/bin/env bash
# After Terraform has applied an environment, push its outputs into the matching
# GitHub *environment* variables (AZURE_CLIENT_ID, ACR_NAME, AKS_NAME, ...).
#
# Usage: ./scripts/set-github-env-vars.sh <dev|prod>     (needs: az login, gh auth login, terraform, jq)
set -euo pipefail

ENV_NAME="${1:?usage: $0 <dev|prod>}"
cd "$(dirname "$0")/../infra"

REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)
terraform init -reconfigure -input=false \
  -backend-config="resource_group_name=$(gh variable get TFSTATE_RG)" \
  -backend-config="storage_account_name=$(gh variable get TFSTATE_SA)" \
  -backend-config="container_name=$(gh variable get TFSTATE_CONTAINER)" \
  -backend-config="key=aks-${ENV_NAME}.tfstate" \
  -backend-config="use_azuread_auth=true"

terraform output -json github_environment_variables \
  | jq -r 'to_entries[] | [.key, .value] | @tsv' \
  | while IFS=$'\t' read -r KEY VALUE; do
      echo "set $KEY ($ENV_NAME)"
      gh variable set "$KEY" --repo "$REPO" --env "$ENV_NAME" --body "$VALUE"
    done
