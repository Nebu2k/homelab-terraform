terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
    unifi = {
      source  = "ubiquiti-community/unifi"
      version = "~> 0.70"
    }
  }
}

# Only reads the credential below, nothing in this stack lives in AWS.
provider "aws" {
  region  = "eu-central-1"
  profile = "homelab"
}

data "aws_caller_identity" "current" {}

ephemeral "aws_ssm_parameter" "credential" {
  arn = "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/terraform/unifi"
}

# The gateway directly, not its Traefik hostname: this stack has to work while
# the cluster is down.
provider "unifi" {
  api_url        = var.unifi_api_url
  username       = var.unifi_username
  password       = ephemeral.aws_ssm_parameter.credential.value
  allow_insecure = true
}

# Built in, only looked up. All LANs sit in this zone.
data "unifi_firewall_zone" "internal" {
  name = "Internal"
}
