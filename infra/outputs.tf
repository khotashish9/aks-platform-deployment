output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.this.name
}

output "oidc_issuer_url" {
  value = azurerm_kubernetes_cluster.this.oidc_issuer_url
}

output "acr_login_server" {
  value = azurerm_container_registry.this.login_server
}

output "key_vault_name" {
  value = azurerm_key_vault.this.name
}

output "app_identity_client_id" {
  value = azurerm_user_assigned_identity.app.client_id
}

# Consumed by scripts/set-github-env-vars.sh -> GitHub *environment* variables
output "github_environment_variables" {
  value = {
    AZURE_CLIENT_ID        = azurerm_user_assigned_identity.github_deploy.client_id
    ACR_NAME               = azurerm_container_registry.this.name
    AKS_NAME               = azurerm_kubernetes_cluster.this.name
    AKS_RESOURCE_GROUP     = azurerm_resource_group.this.name
    KEYVAULT_NAME          = azurerm_key_vault.this.name
    APP_IDENTITY_CLIENT_ID = azurerm_user_assigned_identity.app.client_id
  }
}
