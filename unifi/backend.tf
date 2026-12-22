terraform {
  backend "s3" {
    bucket  = "homelab-elmstreet79-terraform-state"
    key     = "homelab/unifi/terraform.tfstate"
    region  = "eu-central-1"
    profile = "homelab"
    encrypt = true

    use_lockfile = true
  }
}
