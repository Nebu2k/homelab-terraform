# ===========================================
# DHCP reservations
# ===========================================
#
# Dropping an entry makes the controller forget the client, which is what clears
# the reservation. UniFi lists the device again as soon as it shows up.

resource "unifi_client" "reservation" {
  for_each = var.reservations

  mac      = each.value.mac
  name     = each.value.name
  fixed_ip = each.value.ip
}
