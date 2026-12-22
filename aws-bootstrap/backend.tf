terraform {
  backend "s3" {
    bucket  = "homelab-elmstreet79-terraform-state"
    key     = "homelab/aws-bootstrap/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true

    use_lockfile = true
  }
}
