# ===========================================
# WLAN
# ===========================================
#
# The passphrase is not managed: without a passphrase argument the provider
# neither stores nor sends one, so it stays out of the code and of the state.
# Change it in the UI. Only a new WLAN needs one, through passphrase_wo.
#
# The guest VLANs bring their own access points and have no WLAN here.

data "unifi_client_qos_rate" "default" {
  name = "Default"
}

resource "unifi_wlan" "main" {
  name          = var.wlan_name
  enabled       = true
  security      = "wpapsk"
  network_id    = unifi_network.this["main"].id
  user_group_id = data.unifi_client_qos_rate.default.id
  wlan_bands    = ["2g", "5g"]

  lifecycle {
    prevent_destroy = true
  }
}
