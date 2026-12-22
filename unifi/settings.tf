# ===========================================
# Site settings
# ===========================================
#
# Blocks that are missing here are not managed.

resource "unifi_setting" "site" {
  # Mode and honeypot addresses are private: a published honeypot catches nobody.
  ips = {
    ips_mode         = var.threat_detection.mode
    enabled_networks = [for key in ["main", "guest_1", "guest_2"] : unifi_network.this[key].id]
    honeypot_enabled = true
    honeypot = [
      for key in ["guest_1", "guest_2", "main"] : {
        ip_address = var.threat_detection.honeypots[key]
        network_id = unifi_network.this[key].id
        version    = "v4"
      }
    ]
  }

  auto_speedtest = {
    enabled   = true
    cron_expr = "0 4 * * *"
  }

  usg = {
    upnp = {
      enabled         = true
      nat_pmp_enabled = true
      secure_mode     = true
      wan_interface   = "WAN"
    }
  }
}
