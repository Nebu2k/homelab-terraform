# ===========================================
# IP and port groups
# ===========================================

locals {
  address_groups = {
    blocky_v4   = { name = "Blocky ipv4", members = local.resolvers_v4 }
    traefik     = { name = "Traefik", members = [local.traefik_ip] }
    nas         = { name = "Time Machine / SMB", members = [var.reservations["nas"].ip] }
    macmini     = { name = "Macmini (Plex)", members = [var.reservations["macmini"].ip] }
    k8s_cluster = { name = "K8s Cluster", members = ["192.168.2.20-192.168.2.29"] }
  }
}

resource "unifi_firewall_group" "address" {
  for_each = local.address_groups

  name    = each.value.name
  type    = "address-group"
  members = each.value.members
}

resource "unifi_firewall_group" "blocky_v6" {
  name    = "Blocky ipv6"
  type    = "ipv6-address-group"
  members = local.resolvers_v6
}

resource "unifi_firewall_group" "web" {
  name    = "HTTP/HTTPS"
  type    = "port-group"
  members = ["80", "443"]
}

# ===========================================
# Exceptions to the guest isolation
# ===========================================
#
# Every policy here is an ALLOW, and UniFi files custom policies ahead of its
# predefined ones, so their order does not matter. The provider could not set it
# anyway, index is read-only.
#
# Two mistakes leave a policy that never matches, and the UI accepts both. The
# table below has no field for either:
#   - a private destination IP in zone External. Both ends are always Internal.
#   - the service port on the source side. Clients connect from a high port.

locals {
  guests = ["guest_1", "guest_2"]

  # from:    network keys, or from_group for an address group
  # to:      address group, or to_ip for a single address
  # respond: UniFi's "Auto Allow Return Traffic"
  policies = {
    blocky_v4 = {
      name     = "Blocky"
      from     = local.guests
      to_group = unifi_firewall_group.address["blocky_v4"].id
      protocol = "tcp_udp"
      port     = "53"
      respond  = true
    }
    blocky_v6 = {
      name       = "Blocky ipv6"
      from       = local.guests
      to_group   = unifi_firewall_group.blocky_v6.id
      ip_version = "IPV6"
      protocol   = "tcp_udp"
      port       = "53"
      respond    = true
    }
    # Required, not a convenience: the guests use the homelab resolvers and get
    # *.elmstreet79.de rewritten to Traefik's internal address.
    traefik = {
      name       = "Traefik"
      from       = local.guests
      to_group   = unifi_firewall_group.address["traefik"].id
      protocol   = "tcp"
      port_group = unifi_firewall_group.web.id
      respond    = true
    }
    plex = {
      name     = "Plex"
      from     = local.guests
      to_group = unifi_firewall_group.address["macmini"].id
      protocol = "tcp"
      port     = "32400"
    }
    time_machine = {
      name     = "TimeMachine"
      from     = local.guests
      to_group = unifi_firewall_group.address["nas"].id
      protocol = "tcp"
      port     = "445"
    }
    content_cache = {
      name     = "Apple Content Cache"
      from     = local.guests
      to_group = unifi_firewall_group.address["macmini"].id
      protocol = "tcp"
      port     = "8484"
      respond  = true
    }
    dreambox = {
      name  = "Dreambox"
      from  = ["guest_2"]
      to_ip = var.reservations["dreambox"].ip
    }
    # Pods leave the cluster with their node's address.
    ha_wallbox = {
      name       = "HA → Wallbox"
      from_group = unifi_firewall_group.address["k8s_cluster"].id
      to_ip      = var.reservations["wallbox"].ip
      protocol   = "tcp"
      port       = "80"
      respond    = true
    }
  }
}

resource "unifi_firewall_policy" "allow" {
  for_each = local.policies

  name                 = each.value.name
  action               = "ALLOW"
  enabled              = true
  ip_version           = try(each.value.ip_version, "IPV4")
  protocol             = try(each.value.protocol, "all")
  create_allow_respond = try(each.value.respond, false)
  logging              = false

  source = {
    zone_id            = data.unifi_firewall_zone.internal.id
    matching_target    = can(each.value.from) ? "NETWORK" : "IP"
    network_ids        = try([for key in each.value.from : unifi_network.this[key].id], null)
    ip_group_id        = try(each.value.from_group, null)
    port_matching_type = "ANY"
  }

  destination = {
    zone_id         = data.unifi_firewall_zone.internal.id
    matching_target = "IP"
    ip_group_id     = try(each.value.to_group, null)
    ips             = try([each.value.to_ip], null)
    port_matching_type = (
      can(each.value.port) ? "SPECIFIC" :
      can(each.value.port_group) ? "OBJECT" : "ANY"
    )
    port          = try(each.value.port, null)
    port_group_id = try(each.value.port_group, null)
  }
}
