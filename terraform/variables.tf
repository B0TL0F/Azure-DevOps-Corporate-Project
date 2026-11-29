variable "subscription_id" {
  type        = string
  description = "subscription id"
}

variable "location" {
  type        = string
  description = "location for resources"
  default     = "southindia"
}

variable "resource_group_name" {
  type        = string
  description = "resource group name"
  default     = "rg-shackpulse"
}

variable "acr_name" {
  type        = string
  description = "Container Registry Name"
}

variable "my_ip_cidr" {
  type        = string
  description = "My Public IP"
}

variable "vm_size" {
  type        = string
  description = "VM sizing"
  default     = "Standard_B2as_v2"
}

variable "sshkey" {
  type        = string
  description = "SSH Public key"
  default     = "~/.ssh/shackpulse_k3s.pub"
}

variable "vm_size_ansible" {
  type        = string
  description = "Ansible VM sizing"
  default     = "Standard_B2ats_v2"
}
