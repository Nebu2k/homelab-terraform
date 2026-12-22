# ===========================================
# Port forwards
# ===========================================
#
# Which hostnames resolve to these is decided in the cloudflare stack. UPnP can
# open further ports at runtime, see settings.tf.

locals {
  port_forwards = {
    web  = { name = "HTTP/HTTPS", ports = "80,443", to = local.traefik_ip, protocol = "tcp" }
    plex = { name = "Plex", ports = "32400", to = var.reservations["macmini"].ip, protocol = "tcp_udp" }
  }
}

resource "unifi_port_forward" "this" {
  for_each = local.port_forwards

  name     = each.value.name
  enabled  = true
  protocol = each.value.protocol

  wan = {
    port = each.value.ports
  }

  forward = {
    ip   = each.value.to
    port = each.value.ports
  }

  destination_ips = [
    { interface = "wan", destination_ip = "any" },
    { interface = "wan2", destination_ip = "any" },
  ]

  # The controller stores "all", the provider only accepts "both" and would
  # clear the field.
  lifecycle {
    ignore_changes = [wan.interface]
  }
}
