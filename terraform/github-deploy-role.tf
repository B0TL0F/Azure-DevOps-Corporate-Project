# A small custom role: it can only read the VM and run commands on it
resource "azurerm_role_definition" "vm_run_command" {
  name        = "shackpulse-vm-run-command"
  scope       = azurerm_resource_group.resourcegrp.id
  description = "Run commands on a VM for deployment"

  permissions {
    actions = [
      "Microsoft.Compute/virtualMachines/read",
      "Microsoft.Compute/virtualMachines/runCommand/action",
    ]
  }

  assignable_scopes = [azurerm_resource_group.resourcegrp.id]
}

# Give the role to the GitHub identity, only on the k3s VM
resource "azurerm_role_assignment" "github_deploy" {
  scope              = azurerm_linux_virtual_machine.vm_linux.id
  role_definition_id = azurerm_role_definition.vm_run_command.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.github.principal_id
}
