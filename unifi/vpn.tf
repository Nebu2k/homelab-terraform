# ===========================================
# WireGuard clients
# ===========================================
#
# Only the peers. The server stays in the UI: if the provider ever writes it
# without being shown its private key, it generates a new one, and every client
# is locked out.

data "unifi_network" "vpn" {
  name = "HomeLab VPN"
}

resource "unifi_wireguard_peer" "this" {
  for_each = var.vpn_clients

  network_id     = data.unifi_network.vpn.id
  name           = each.value.name
  interface_ip   = each.value.ip
  interface_ipv6 = each.value.ipv6
  public_key     = each.value.public_key
}
