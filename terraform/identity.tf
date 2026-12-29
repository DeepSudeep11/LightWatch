resource "azurerm_user_assigned_identity" "lightwatch" {
  name                = "lightwatch-identity-11"
  location            = data.azurerm_resource_group.existing.location
  resource_group_name = data.azurerm_resource_group.existing.name

  tags = local.common_tags
}