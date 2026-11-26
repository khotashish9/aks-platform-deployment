#!/usr/bin/env bash
# One-time bootstrap (run locally as a subscription Owner):
#   - Terraform remote state storage account
#   - Entra app + federated credentials so GitHub Actions can run Terraform via OIDC (no secrets)
#   - GitHub repo variables + dev/prod environments (if `gh` is installed & logged in)
#
# Usage: ./scripts/bootstrap.sh <github-org>/<repo> [location]
set -euo pipefail

REPO_FULL="${1:?usage: $0 <github-org>/<repo> [location]}"
LOCATION="${2:-centralindia}"

SUB_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)
SUFFIX=$(echo -n "$SUB_ID" | sha1sum | cut -c1-8)

STATE_RG="rg-tfstate"
STATE_SA="sttfstate${SUFFIX}"
STATE_CONTAINER="tfstate"
APP_NAME="sp-github-terraform-${REPO_FULL//\//-}"

echo ">> Subscription: $SUB_ID  Tenant: $TENANT_ID"

# ---- remote state ----------------------------------------------------------
az group create -n "$STATE_RG" -l "$LOCATION" -o none
if ! az storage account show -n "$STATE_SA" -g "$STATE_RG" >/dev/null 2>&1; then
  az storage account create -n "$STATE_SA" -g "$STATE_RG" -l "$LOCATION" \
    --sku Standard_GRS --kind StorageV2 --min-tls-version TLS1_2 \
    --allow-blob-public-access false -o none
  az storage account blob-service-properties update --account-name "$STATE_SA" -g "$STATE_RG" \
    --enable-versioning true --enable-delete-retention true --delete-retention-days 30 -o none
fi
az storage container create --account-name "$STATE_SA" -n "$STATE_CONTAINER" --auth-mode key -o none
SA_ID=$(az storage account show -n "$STATE_SA" -g "$STATE_RG" --query id -o tsv)

# ---- Entra app for Terraform (GitHub OIDC) -----------------------------------
APP_ID=$(az ad app list --display-name "$APP_NAME" --query "[0].appId" -o tsv)
[ -n "$APP_ID" ] || APP_ID=$(az ad app create --display-name "$APP_NAME" --query appId -o tsv)
az ad sp show --id "$APP_ID" >/dev/null 2>&1 || az ad sp create --id "$APP_ID" -o none
SP_OID=$(az ad sp show --id "$APP_ID" --query id -o tsv)

for SUBJECT in "pull_request" "environment:dev" "environment:prod"; do
  NAME="gh-$(echo "$SUBJECT" | tr ':' '-')"
  EXISTS=$(az ad app federated-credential list --id "$APP_ID" --query "[?name=='$NAME'] | [0].name" -o tsv)
  if [ -z "$EXISTS" ]; then
    az ad app federated-credential create --id "$APP_ID" --parameters "{
      \"name\": \"$NAME\",
      \"issuer\": \"https://token.actions.githubusercontent.com\",
      \"subject\": \"repo:${REPO_FULL}:${SUBJECT}\",
      \"audiences\": [\"api://AzureADTokenExchange\"]}" -o none
  fi
done

# ---- RBAC for the Terraform identity ----------------------------------------
# Contributor creates resources; User Access Administrator lets Terraform create role assignments.
# Tighten later: scope to specific resource groups / use a constrained RBAC-admin role.
for ROLE in "Contributor" "User Access Administrator"; do
  az role assignment create --assignee-object-id "$SP_OID" --assignee-principal-type ServicePrincipal \
    --role "$ROLE" --scope "/subscriptions/$SUB_ID" -o none
done
az role assignment create --assignee-object-id "$SP_OID" --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none

# You (for local terraform runs / set-github-env-vars.sh)
ME=$(az ad signed-in-user show --query id -o tsv 2>/dev/null || true)
if [ -n "$ME" ]; then
  az role assignment create --assignee-object-id "$ME" --assignee-principal-type User \
    --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none || true
fi

# State is accessed with Entra ID only from now on (no storage keys)
az storage account update -n "$STATE_SA" -g "$STATE_RG" --allow-shared-key-access false -o none

# ---- GitHub config ------------------------------------------------------------
if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
  echo ">> Configuring GitHub repo $REPO_FULL"
  gh variable set AZURE_TENANT_ID       --repo "$REPO_FULL" --body "$TENANT_ID"
  gh variable set AZURE_SUBSCRIPTION_ID --repo "$REPO_FULL" --body "$SUB_ID"
  gh variable set AZURE_CLIENT_ID_TF    --repo "$REPO_FULL" --body "$APP_ID"
  gh variable set TFSTATE_RG            --repo "$REPO_FULL" --body "$STATE_RG"
  gh variable set TFSTATE_SA            --repo "$REPO_FULL" --body "$STATE_SA"
  gh variable set TFSTATE_CONTAINER     --repo "$REPO_FULL" --body "$STATE_CONTAINER"
  for E in dev prod; do gh api -X PUT "repos/$REPO_FULL/environments/$E" --silent; done
  echo ">> Created environments dev & prod. Add required reviewers to 'prod' in Settings > Environments."
else
  cat <<MSG
>> 'gh' not available. Set these GitHub *repository variables* manually:
   AZURE_TENANT_ID=$TENANT_ID
   AZURE_SUBSCRIPTION_ID=$SUB_ID
   AZURE_CLIENT_ID_TF=$APP_ID
   TFSTATE_RG=$STATE_RG
   TFSTATE_SA=$STATE_SA
   TFSTATE_CONTAINER=$STATE_CONTAINER
   and create GitHub environments: dev, prod
MSG
fi
echo ">> Bootstrap complete."
