resource "azurerm_container_registry" "this" {
  name                          = local.acr_name
  resource_group_name           = azurerm_resource_group.this.name
  location                      = azurerm_resource_group.this.location
  sku                           = var.acr_sku
  admin_enabled                 = false # no shared admin creds, Entra ID / managed identity only
  anonymous_pull_enabled        = false
  public_network_access_enabled = true # Premium + private endpoint for strict prod
  retention_policy_in_days      = var.acr_sku == "Premium" ? 30 : null # purge untagged manifests
  tags                          = local.tags
}

# AKS nodes (kubelet identity) can pull images
resource "azurerm_role_assignment" "kubelet_acr_pull" {
  scope                            = azurerm_container_registry.this.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}
