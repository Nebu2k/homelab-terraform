# ===========================================
# Provider Credentials
# ===========================================

variable "unifi_api_url" {
  description = "UniFi gateway URL, without a path"
  type        = string
  default     = "https://192.168.2.1"
}

variable "unifi_username" {
  description = "Local UniFi admin. A read-only one is enough for plan, apply needs write access to Network"
  type        = string
}

variable "unifi_password" {
  description = "Password of the local UniFi admin"
  type        = string
  sensitive   = true
}

# ===========================================
# Private values
# ===========================================
# No defaults on purpose. The repo is public, so names of people and devices
# stay in terraform.tfvars, and an empty default would turn a missing tfvars
# into a plan that destroys every reservation.

variable "network_names" {
  description = "Display name per network key (main, guest_1, guest_2)"
  type        = map(string)
}

variable "wlan_name" {
  description = "SSID. Private because public wardriving maps tie an SSID to an address"
  type        = string
}

variable "pppoe_username" {
  description = "Login of the internet connection"
  type        = string
}

variable "gateway_mac" {
  description = "MAC address of the UniFi gateway"
  type        = string
}

variable "vpn_clients" {
  description = "WireGuard peers. ip and ipv6 are the tunnel addresses"
  type = map(object({
    name       = string
    ip         = string
    ipv6       = optional(string)
    public_key = string
  }))
}

variable "threat_detection" {
  description = "IDS/IPS mode and the honeypot address per network key"
  type = object({
    mode      = string
    honeypots = map(string)
  })
}

variable "reservations" {
  description = "DHCP reservations. The key is free, firewall.tf refers to some of them by it. name is the UniFi alias, leave it out to keep the hostname"
  type = map(object({
    mac  = string
    ip   = string
    name = optional(string)
  }))

  validation {
    condition     = length(distinct([for r in var.reservations : r.ip])) == length(var.reservations)
    error_message = "Two reservations share an IP."
  }

  validation {
    condition     = length(distinct([for r in var.reservations : lower(r.mac)])) == length(var.reservations)
    error_message = "Two reservations share a MAC."
  }

  validation {
    condition = alltrue([
      for r in var.reservations :
      !startswith(r.ip, "192.168.2.") || try(tonumber(split(".", r.ip)[3]) < 100, false)
    ])
    error_message = "Reservations in 192.168.2.0/24 stay below .100: .100-.199 is DHCP, .240-.253 belongs to MetalLB."
  }
}
