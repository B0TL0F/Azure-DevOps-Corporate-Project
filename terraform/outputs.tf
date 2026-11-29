output "registryname" {
  value = azurerm_container_registry.containerreg.name
}

output "registryloginsv" {
  value = azurerm_container_registry.containerreg.login_server
}

output "github_client_id" {
  value = azurerm_user_assigned_identity.github.client_id
}

output "public_ip" {
  value = azurerm_public_ip.vmpublicip.ip_address
}

output "k3s_private_ip" {
  value = azurerm_linux_virtual_machine.vm_linux.private_ip_address
}

output "ansible_public_ip" {
  value = azurerm_public_ip.ansiblepip.ip_address
}
