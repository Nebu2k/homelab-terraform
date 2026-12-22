terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
    proxmox = {
      source = "bpg/proxmox"
      # Lower bound 0.111.1: older versions do not know the
      # proxmox_download_file resource type yet.
      version = ">= 0.111.1, < 1.0.0"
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
  arn = "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/terraform/proxmox"
}

provider "proxmox" {
  endpoint = var.proxmox_endpoint
  username = var.proxmox_username
  password = ephemeral.aws_ssm_parameter.credential.value
  insecure = var.proxmox_insecure

  ssh {
    agent    = true
    username = var.proxmox_ssh_username
  }
}
