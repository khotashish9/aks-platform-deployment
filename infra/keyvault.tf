resource "azurerm_key_vault" "this" {
  name                          = local.kv_name
  location                      = azurerm_resource_group.this.location
  resource_group_name           = azurerm_resource_group.this.name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true # RBAC instead of access policies
  purge_protection_enabled      = true
  soft_delete_retention_days    = local.is_prod ? 90 : 14
  public_network_access_enabled = true # switch to false + private endpoint for strict prod

  network_acls {
    default_action = "Allow" # "Deny" + private endpoint / VNet rules for strict prod
    bypass         = "AzureServices"
  }

  tags = local.tags
}

# Whoever runs Terraform may create secrets (placeholders below)
resource "azurerm_role_assignment" "kv_terraform" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "kv_admins" {
  for_each             = toset(var.admin_group_object_ids)
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = each.value
  principal_type       = "Group"
}

# RBAC propagation can take a minute
resource "time_sleep" "kv_rbac" {
  depends_on      = [azurerm_role_assignment.kv_terraform]
  create_duration = "60s"
}

# Placeholders only. Real values: `az keyvault secret set ...` (never in tfvars / state).
resource "azurerm_key_vault_secret" "placeholders" {
  for_each     = toset(var.key_vault_secret_names)
  name         = each.value
  value        = "CHANGE_ME"
  key_vault_id = azurerm_key_vault.this.id
  content_type = "text/plain"

  depends_on = [time_sleep.kv_rbac]

  lifecycle {
    ignore_changes = [value, tags]
  }
}

resource "azurerm_monitor_diagnostic_setting" "kv" {
  name                       = "to-log-analytics"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category_group = "audit"
  }
}
