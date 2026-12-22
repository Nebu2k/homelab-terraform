# ===========================================
# Networks
# ===========================================
#
# All three sit in the Internal zone, and Internal to Internal is allowed. What
# separates the guest VLANs is network_isolation alone: it puts the subnet into
# the predefined "Isolated Networks" block. The exceptions are in firewall.tf.

locals {
  networks = {
    main = {
      subnet       = "192.168.2.1/24"
      vlan         = null
      dhcp_start   = "192.168.2.100"
      dhcp_stop    = "192.168.2.199"
      isolated     = false
      ipv6_aliases = ["fd2e:9a71:c3b5::1/64"]
    }
    guest_1 = {
      subnet       = "192.168.4.1/24"
      vlan         = 4
      dhcp_start   = "192.168.4.6"
      dhcp_stop    = "192.168.4.254"
      isolated     = true
      ipv6_aliases = []
    }
    guest_2 = {
      subnet       = "192.168.5.1/24"
      vlan         = 5
      dhcp_start   = "192.168.5.6"
      dhcp_stop    = "192.168.5.254"
      isolated     = true
      ipv6_aliases = []
    }
  }

  # Cluster instance first, then the LXC on pve.
  resolvers_v4 = ["192.168.2.253", "192.168.2.254"]
  resolvers_v6 = ["fd2e:9a71:c3b5::254", "fd2e:9a71:c3b5::253"]

  traefik_ip = "192.168.2.250"
}

resource "unifi_network" "this" {
  for_each = local.networks

  name               = var.network_names[each.key]
  subnet             = each.value.subnet
  vlan               = each.value.vlan
  domain_name        = "elmstreet79.de"
  setting_preference = "manual"
  network_isolation  = each.value.isolated

  dhcp_server = {
    enabled = true
    start   = each.value.dhcp_start
    stop    = each.value.dhcp_stop
    dns = {
      enabled = true
      servers = local.resolvers_v4
    }
  }

  # Prefix delegation from the ISP. Its prefix rotates, so the resolvers are
  # announced under the ULA that main carries as an alias.
  ipv6 = {
    interface_type     = "pd"
    setting_preference = "manual"
    aliases            = each.value.ipv6_aliases
  }

  # The DHCPv6 server is off, clients use SLAAC. The block is here for dns, which
  # is also what the router advertisements carry. The provider sends the block as
  # a whole, so the range stays spelled out.
  dhcp_v6_server = {
    enabled = false
    start   = "::2"
    stop    = "::7d1"
    lease   = 86400
    dns = {
      auto    = false
      servers = local.resolvers_v6
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
