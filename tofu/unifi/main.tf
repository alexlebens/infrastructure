resource "unifi_network" "this" {
  for_each = local.networks

  name    = each.key
  purpose = "corporate"

  vlan_id = each.value.vlan_id
  subnet  = each.value.subnet

  dhcp_enabled = true
  dhcp_start   = each.value.dhcp_start
  dhcp_stop    = each.value.dhcp_stop
  domain_name  = "alexlebens.dev"

  dhcpd_boot_enabled  = try(each.value.pxe != null, false)
  dhcpd_boot_server   = try(each.value.pxe.server, null)
  dhcpd_boot_filename = try(each.value.pxe.filename, null)

  igmp_snooping = false
}

resource "unifi_network" "lan" {
  for_each = local.lan_networks

  name    = each.key
  purpose = "corporate"

  vlan_id = each.value.vlan_id
  subnet  = each.value.subnet

  dhcp_enabled = true
  dhcp_start   = each.value.dhcp_start
  dhcp_stop    = each.value.dhcp_stop
  dhcp_dns     = each.value.dhcp_dns

  dhcpd_boot_enabled = false
  igmp_snooping      = false
  multicast_dns      = true

  lifecycle {
    prevent_destroy = true
  }
}
