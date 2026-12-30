resource "azurerm_storage_account" "lightwatch" {
  name                     = "lightwatchst11lw2026"
  resource_group_name      = data.azurerm_resource_group.existing.name
  location                 = data.azurerm_resource_group.existing.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  # Network and transport security
  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  # Microsoft Entra ID authentication
  default_to_oauth_authentication = true
  shared_access_key_enabled       = false
  local_user_enabled              = false

  tags = local.common_tags
}

resource "azurerm_storage_container" "lightwatch_releases" {
  name                  = "lightwatch-releases"
  storage_account_id    = azurerm_storage_account.lightwatch.id
  container_access_type = "private"
}