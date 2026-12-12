moved {
  from = unifi_network.this["cl02fd"]
  to   = unifi_network.this["cl01tl"]
}

moved {
  from = unifi_network.this["cl03fd"]
  to   = unifi_network.this["cl02tl"]
}

moved {
  from = unifi_network.this["cl04fd"]
  to   = unifi_network.this["cl03tl"]
}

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
