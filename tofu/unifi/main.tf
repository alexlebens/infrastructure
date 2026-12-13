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

import {
  to = unifi_network.lan["Tengu"]
  id = "0ea99763-3a59-424e-9e8f-c99ced245bdb"
}

import {
  to = unifi_network.lan["Kitsune"]
  id = "1c7f2931-8ed1-45f0-a205-905755f74778"
}

import {
  to = unifi_network.lan["Tanuki"]
  id = "deba63a6-3044-4a16-a40d-dc912e45373d"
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
