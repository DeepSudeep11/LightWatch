
variable "resource_group_name" {
  description = "Trainer-assigned Azure resource group"
  type        = string
  default     = "RG-Birlasoft11"
}

variable "location" {
  description = "Approved Azure deployment region"
  type        = string
  default     = "centralindia"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "LightWatch"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "Training"
}

variable "team_name" {
  description = "Assigned project team"
  type        = string
  default     = "LightWatch-Team"
}

variable "owner" {
  description = "Assigned resource owner"
  type        = string
  default     = "participant11"
}

variable "vm_name" {
  description = "LightWatch Linux VM name"
  type        = string
  default     = "lightwatch-vm"
}

variable "vm_size" {
  description = "VM size approved by the trainer"
  type        = string
}

variable "admin_username" {
  description = "Linux VM administrator username"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Local SSH public key path"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "admin_source_ip" {
  description = "Approved public IP CIDR allowed to SSH"
  type        = string
  sensitive   = true
}

variable "vnet_address_space" {
  description = "Virtual network address space"
  type        = list(string)
  default     = ["10.20.0.0/16"]
}

variable "subnet_address_prefixes" {
  description = "Application subnet address space"
  type        = list(string)
  default     = ["10.20.1.0/24"]
}
