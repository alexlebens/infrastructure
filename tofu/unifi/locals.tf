# ==============================================================================
# Kubernetes Cluster Networks
#
# One routed VLAN per Talos cluster. Keys are the cluster names. Fields:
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
  networks = {
    # Reserved for future cl01tl subnet migration (cl01tl currently runs on Tanuki VLAN 3)
    "cl01tl" = {
      vlan_id    = 4
      subnet     = "10.236.0.1/24"
      dhcp_start = "10.236.0.100"
      dhcp_stop  = "10.236.0.200"
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe.efi"
      }
    }
    "cl02tl" = {
      vlan_id    = 5
      subnet     = "10.238.0.1/24"
      dhcp_start = "10.238.0.100"
      dhcp_stop  = "10.238.0.200"
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe-arm64.efi"
      }
    }
    "cl03tl" = {
      vlan_id    = 6
      subnet     = "10.240.0.1/24"
      dhcp_start = "10.240.0.100"
      dhcp_stop  = "10.240.0.200"
      pxe = {
        server   = "10.232.1.61"
        filename = "ipxe.efi"
      }
    }
  }
}
