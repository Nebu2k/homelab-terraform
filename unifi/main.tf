terraform {
  required_version = ">= 1.7"

  required_providers {
    unifi = {
      source  = "ubiquiti-community/unifi"
      version = "~> 0.70"
    }
  }
}

# The gateway directly, not its Traefik hostname: this stack has to work while
# the cluster is down.
provider "unifi" {
  api_url        = var.unifi_api_url
  username       = var.unifi_username
  password       = var.unifi_password
  allow_insecure = true
}

# Built in, only looked up. All LANs sit in this zone.
data "unifi_firewall_zone" "internal" {
  name = "Internal"
}
