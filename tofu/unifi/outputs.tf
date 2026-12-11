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
