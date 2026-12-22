# ===========================================
# WAN
# ===========================================
#
# The PPPoE password is not managed, the provider leaves it alone as long as no
# password argument is set.

resource "unifi_wan" "main" {
  name     = "Internet 1"
  type     = "pppoe"
  type_v6  = "dhcpv6"
  username = var.pppoe_username

  # The ISP delegates a /56, the networks take their /64 out of it.
  dhcpv6 = {
    wan_delegation_type = "pd"
    pd = {
      size      = 56
      size_auto = false
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
