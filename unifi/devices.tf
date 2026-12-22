# ===========================================
# Gateway ports
# ===========================================
#
# A guest household hangs off a gateway port by cable. The native network of
# that port is what puts it into its VLAN.
#
# Access points and the switch are not managed: the provider rewrites the whole
# radio table of an access point on every change, even a new name.

locals {
  gateway_ports = {
    1 = { network = "guest_2", forward = "native", tagged = "block_all" }
    3 = { network = "guest_1", forward = "native", tagged = "block_all" }
    4 = { network = "guest_2", forward = "customize", tagged = "auto" }
  }
}

resource "unifi_device" "gateway" {
  mac = var.gateway_mac

  # A declared port replaces the controller's whole entry for it, so an attribute
  # that is missing here is gone after the apply. The plan does not show that.
  dynamic "port_override" {
    for_each = local.gateway_ports
    content {
      index                  = port_override.key
      name                   = "Port ${port_override.key}"
      setting_preference     = "auto"
      forward                = port_override.value.forward
      native_networkconf_id  = unifi_network.this[port_override.value.network].id
      tagged_vlan_mgmt       = port_override.value.tagged
      autoneg                = true
      isolation              = false
      port_keepalive_enabled = false
      egress_rate_limit      = { enabled = false }
      port_security          = { enabled = false }
    }
  }

  # The provider's default is true: dropping the resource would throw the
  # gateway out of the controller.
  forget_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}
