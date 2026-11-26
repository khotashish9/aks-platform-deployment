data "azurerm_client_config" "current" {}

locals {
  project_clean = lower(replace(var.project, "-", ""))
  name          = "${var.project}-${var.environment}"
  is_prod       = var.environment == "prod"

  # Deterministic suffix -> globally unique names that other environments can compute.
  suffix   = substr(sha1("${var.subscription_id}${var.project}"), 0, 4)
  acr_name = "acr${local.project_clean}${var.environment}${local.suffix}"
  kv_name  = "kv-${var.project}-${var.environment}-${local.suffix}"

  promote_from_acr_id = var.promote_from_environment == null ? null : "/subscriptions/${var.subscription_id}/resourceGroups/rg-${var.project}-${var.promote_from_environment}/providers/Microsoft.ContainerRegistry/registries/acr${local.project_clean}${var.promote_from_environment}${local.suffix}"

  tags = merge({
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
  }, var.tags)
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-${local.name}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = ["10.10.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.10.0.0/22"]
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${local.name}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}
