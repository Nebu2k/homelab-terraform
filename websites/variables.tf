# ===========================================
# Sites
# ===========================================

# One entry per website. `canonical` decides which of the two hostnames wins;
# the other one gets a 301 to it. Deploys are not in scope here: they run from
# each repo's GitHub Action, and there is no provider resource for a worker's
# repo connection anyway.
variable "sites" {
  description = "Websites by domain, with the hostname that should win"
  type = map(object({
    canonical = string # "apex" or "www"

    # HSTS with includeSubDomains. Browsers apply it to every subdomain of the
    # zone, so a zone carrying more than the website has to opt out: a service
    # on plain HTTP would be unreachable, and stay so for the max-age.
    hsts_subdomains = optional(bool, true)

    # Whether the redirected hostname is a custom domain on the Worker as well.
    # Only then can the redirect skip a path and still be answered.
    both_hosts_on_worker = optional(bool, false)

    # Whether the Worker also answers on mta-sts.<domain>. Only the policy file
    # is meant to be read there, every other path goes to the canonical host.
    mta_sts = optional(bool, false)
  }))

  default = {
    "elmstreet79.de" = {
      canonical            = "www"
      hsts_subdomains      = false
      both_hosts_on_worker = true
    }
    "seb-it.com"            = { canonical = "apex", mta_sts = true }
    "homeworx.solutions"    = { canonical = "apex" }
    "haushelden-service.de" = { canonical = "apex" }
    "peters.club"           = { canonical = "apex" }
  }

  validation {
    condition     = alltrue([for s in var.sites : contains(["apex", "www"], s.canonical)])
    error_message = "canonical must be either \"apex\" or \"www\"."
  }
}
