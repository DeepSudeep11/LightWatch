resource "azurerm_virtual_network" "lightwatch" {
  name                = "lightwatch-vnet"
  location            = data.azurerm_resource_group.existing.location
  resource_group_name = data.azurerm_resource_group.existing.name
  address_space       = var.vnet_address_space

  tags = local.common_tags
}

resource "azurerm_subnet" "lightwatch" {
  name                 = "lightwatch-subnet"
  resource_group_name  = data.azurerm_resource_group.existing.name
  virtual_network_name = azurerm_virtual_network.lightwatch.name
  address_prefixes     = var.subnet_address_prefixes
}
