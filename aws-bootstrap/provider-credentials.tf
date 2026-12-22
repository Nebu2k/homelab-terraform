# What the other stacks log in with, one parameter per stack. The values are
# write-only and never reach the state.
#
# To write a new value, raise the number and pass the value in
# var.provider_credentials, see README.md.
locals {
  provider_credentials = {
    cloudflare = 1
    proxmox    = 1
    unifi      = 1
    websites   = 1
  }
}

variable "provider_credentials" {
  description = "New values by stack, only read for a stack whose number changed"
  type        = map(string)
  default     = {}
  ephemeral   = true
  sensitive   = true
}

resource "aws_ssm_parameter" "provider_credentials" {
  for_each = local.provider_credentials

  name = "/terraform/${each.key}"
  type = "SecureString"

  # Without a value AWS rejects the empty string, so a raised number alone
  # fails instead of overwriting a working credential.
  value_wo         = lookup(var.provider_credentials, each.key, "")
  value_wo_version = each.value

  lifecycle {
    prevent_destroy = true
  }
}
