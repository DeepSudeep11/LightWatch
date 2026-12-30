output "resource_group_name" {
  description = "Existing Azure resource group"
  value       = data.azurerm_resource_group.existing.name
}

output "resource_group_location" {
  description = "Azure deployment location"
  value       = data.azurerm_resource_group.existing.location
}

output "vnet_name" {
  description = "LightWatch virtual network"
  value       = azurerm_virtual_network.lightwatch.name
}

output "subnet_id" {
  description = "LightWatch subnet ID"
  value       = azurerm_subnet.lightwatch.id
}

output "nsg_name" {
  description = "LightWatch network security group"
  value       = azurerm_network_security_group.lightwatch.name
}

output "vm_name" {
  description = "LightWatch Linux VM"
  value       = azurerm_linux_virtual_machine.lightwatch.name
}

output "vm_public_ip" {
  description = "LightWatch VM public IP"
  value       = azurerm_public_ip.lightwatch.ip_address
}

output "managed_identity_name" {
  description = "LightWatch User-Assigned Managed Identity"
  value       = azurerm_user_assigned_identity.lightwatch.name
}

output "managed_identity_client_id" {
  description = "Managed Identity Client ID"
  value       = azurerm_user_assigned_identity.lightwatch.client_id
}

output "managed_identity_principal_id" {
  description = "Managed Identity Principal ID"
  value       = azurerm_user_assigned_identity.lightwatch.principal_id
}

output "storage_account_name" {
  description = "LightWatch Azure Storage Account"
  value       = azurerm_storage_account.lightwatch.name
}

output "storage_container_name" {
  description = "Private LightWatch release container"
  value       = azurerm_storage_container.lightwatch_releases.name
}

output "storage_account_id" {
  description = "LightWatch Storage Account resource ID"
  value       = azurerm_storage_account.lightwatch.id
}