output "networks" {
  description = "Managed cluster networks"
  value = {
    for k, v in unifi_network.this : k => {
      id      = v.id
      vlan_id = v.vlan_id
      subnet  = v.subnet
    }
  }
}

output "lan_networks" {
  description = "Managed core LAN networks"
  value = {
    for k, v in unifi_network.lan : k => {
      id      = v.id
      vlan_id = v.vlan_id
      subnet  = v.subnet
    }
  }
}
