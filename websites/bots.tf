# Bot Fight Mode injects a script that stores a cf_clearance cookie for a year,
# and the script cannot be turned off on its own. The privacy pages promise no
# cookies, and a static site has nothing behind it for bots to reach.
resource "cloudflare_bot_management" "site" {
  for_each = var.sites

  zone_id    = data.cloudflare_zone.this[each.key].id
  fight_mode = false
  enable_js  = false
}
