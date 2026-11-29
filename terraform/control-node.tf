
resource "azurerm_public_ip" "ansiblepip" {
  name                = "pip-ansible"
  location            = azurerm_resource_group.resourcegrp.location
  resource_group_name = azurerm_resource_group.resourcegrp.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface" "ansiblenic" {
  name                = "nic-ansible"
  location            = azurerm_resource_group.resourcegrp.location
  resource_group_name = azurerm_resource_group.resourcegrp.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.ansiblepip.id
  }
}

resource "azurerm_linux_virtual_machine" "vm_ansible" {
  name                = "vm-ansible"
  resource_group_name = azurerm_resource_group.resourcegrp.name
  location            = azurerm_resource_group.resourcegrp.location
  size                = var.vm_size_ansible
  admin_username      = "azureuser"
  network_interface_ids = [
    azurerm_network_interface.ansiblenic.id,
  ]
  disable_password_authentication = true

  admin_ssh_key {
    username   = "azureuser"
    public_key = file(var.sshkey)
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
