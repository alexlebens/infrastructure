# ==============================================================================
# UniFi Networks
#
# lan_networks: Core LAN networks (Tengu, Kitsune, Tanuki).
#   vlan_id        802.1Q VLAN ID (null for the default untagged VLAN)
#   subnet         Gateway address + prefix (the gateway is the first host)
#   dhcp_start     First dynamic DHCP address
#   dhcp_stop      Last dynamic DHCP address
#   dhcp_dns       List of DNS server IPs distributed via DHCP
#
# networks: One routed VLAN per Talos Kubernetes cluster. Keys are the cluster names.
#   vlan_id        802.1Q VLAN ID (verify against existing VLANs before apply)
#   subnet         Gateway address + prefix (the gateway is the first host)
#   dhcp_start     First dynamic DHCP address (nodes use static / reserved IPs)
#   dhcp_stop      Last dynamic DHCP address
#   pxe            Optional. Network boot (DHCP options 66/67) served from ps02sn
#                  (hosts/ps02sn/pxe: dnsmasq + Caddy).
#
# Not managed here (routed via Cilium BGP, not UniFi networks):
#   Pod / Service CIDRs and the LoadBalancer IP pools.
# BGP peering itself (FRR config upload on the UDM-Pro) is not supported by the provider.
# ==============================================================================
locals {
  ntp_servers = [
    "10.237.0.31",     # cl02tl chrony
    "162.159.200.1",   # time.cloudflare.com (primary fallback)
    "162.159.200.123", # time.cloudflare.com (secondary fallback)
    "216.239.35.0",    # time1.google.com (tertiary fallback)
  ]

  lan_networks = {
    "Tengu" = {
      vlan_id    = null
      subnet     = "192.168.1.1/24"
      dhcp_start = "192.168.1.6"
      dhcp_stop  = "192.168.1.254"
      dhcp_dns   = ["10.234.0.32", "10.237.0.32"]
    }
    "Kitsune" = {
      vlan_id    = 2
      subnet     = "10.230.0.1/24"
      dhcp_start = "10.230.0.6"
      dhcp_stop  = "10.230.0.254"
      dhcp_dns   = ["10.234.0.32", "10.237.0.32"]
    }
    "Tanuki" = {
      vlan_id    = 3
      subnet     = "10.232.0.1/22"
      dhcp_start = "10.232.0.100"
      dhcp_stop  = "10.232.3.254"
      dhcp_dns   = ["10.234.0.32", "10.237.0.32"]
    }
  }

  networks = {
    "cl01tl" = {
      vlan_id       = 4
      subnet        = "10.236.0.1/24"
      dhcp_start    = "10.236.0.100"
      dhcp_stop     = "10.236.0.200"
      dhcp_dns      = ["10.234.0.32", "10.237.0.32"]
      multicast_dns = true
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe.efi"
      }
    }
    "cl02tl" = {
      vlan_id       = 5
      subnet        = "10.238.0.1/24"
      dhcp_start    = "10.238.0.100"
      dhcp_stop     = "10.238.0.200"
      dhcp_dns      = ["10.234.0.32", "10.237.0.32"]
      multicast_dns = true
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe-arm64.efi"
      }
    }
    "cl03tl" = {
      vlan_id       = 6
      subnet        = "10.240.0.1/24"
      dhcp_start    = "10.240.0.100"
      dhcp_stop     = "10.240.0.200"
      dhcp_dns      = ["10.234.0.32", "10.237.0.32"]
      multicast_dns = true
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe.efi"
      }
    }
  }
}
