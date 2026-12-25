# ===========================================
# Canonical host redirects
# ===========================================
#
# One Single Redirect per zone for the website, 301 from the non-canonical hostname to the
# canonical one. Both hostnames have to exist as custom domains on the Worker,
# otherwise the losing one never reaches Cloudflare and the rule cannot fire.
#
# preserve_query_string stays false on purpose: the wildcard match already
# carries the query string in ${1}, the flag would append it a second time.

locals {
  canonical_host = {
    for domain, site in var.sites :
    domain => site.canonical == "www" ? "www.${domain}" : domain
  }

  redirected_host = {
    for domain, site in var.sites :
    domain => site.canonical == "www" ? domain : "www.${domain}"
  }

  # apex -> www has to name the host; a generic "https://www.*" would match its
  # own target and loop.
  # $${1} escapes the HCL interpolation; Cloudflare gets a literal ${1}.
  match_pattern = {
    for domain, site in var.sites :
    domain => site.canonical == "apex" ? "https://www.*" : "https://${domain}/*"
  }

  replace_pattern = {
    for domain, site in var.sites :
    domain => site.canonical == "apex" ? "https://$${1}" : "https://www.${domain}/$${1}"
  }

  # A 301 is not a security.txt to a scanner, so the file has to answer 200 on
  # the redirected hostname too. Needs both_hosts_on_worker, otherwise the
  # request skips the redirect and reaches nothing.
  security_txt_exception = {
    for domain, site in var.sites :
    domain => site.both_hosts_on_worker ? " and not http.request.uri.path eq \"/.well-known/security.txt\"" : ""
  }
}

resource "cloudflare_ruleset" "canonical_redirect" {
  for_each = var.sites

  zone_id = data.cloudflare_zone.this[each.key].id
  name    = "default"
  kind    = "zone"
  phase   = "http_request_dynamic_redirect"

  rules = concat([{
    # The rule's name in the dashboard.
    description = "${local.redirected_host[each.key]} to ${local.canonical_host[each.key]}"
    expression  = "(http.request.full_uri wildcard r\"${local.match_pattern[each.key]}\"${local.security_txt_exception[each.key]})"
    action      = "redirect"
    enabled     = true

    action_parameters = {
      from_value = {
        status_code = 301
        target_url = {
          expression = "wildcard_replace(http.request.full_uri, r\"${local.match_pattern[each.key]}\", r\"${local.replace_pattern[each.key]}\")"
        }
        preserve_query_string = false
      }
    }
    }], [
    for host in each.value.mta_sts ? ["mta-sts.${each.key}"] : [] : {
      description = "${host} to ${local.canonical_host[each.key]}, except the policy"
      expression  = "(http.host eq \"${host}\" and http.request.uri.path ne \"/.well-known/mta-sts.txt\")"
      action      = "redirect"
      enabled     = true

      action_parameters = {
        from_value = {
          status_code = 301
          target_url = {
            expression = "concat(\"https://${local.canonical_host[each.key]}\", http.request.uri.path)"
          }
          preserve_query_string = false
        }
      }
    }
  ])
}
