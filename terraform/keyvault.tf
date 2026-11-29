# Reads the details of the account you are logged in with (creates nothing)
data "azurerm_client_config" "current" {}

# The Key Vault that stores our secrets
resource "azurerm_key_vault" "keyvault" {
  name                       = "kv-shackpulse-01"
  location                   = azurerm_resource_group.resourcegrp.location
  resource_group_name        = azurerm_resource_group.resourcegrp.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
}

# Lets you add and manage secrets
resource "azurerm_role_assignment" "kv_admin_user" {
  scope                = azurerm_key_vault.keyvault.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Lets the k3s VM read secrets only
resource "azurerm_role_assignment" "kv_vm_reader" {
  scope                = azurerm_key_vault.keyvault.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_virtual_machine.vm_linux.identity[0].principal_id
}
