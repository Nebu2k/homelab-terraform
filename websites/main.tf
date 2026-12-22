terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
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
  arn = "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/terraform/websites"
}

provider "cloudflare" {
  api_token = ephemeral.aws_ssm_parameter.credential.value
}

# The DKIM tokens of elmstreet79.de belong to the SES identity in the aws
# stack, which therefore has to be applied first.
data "terraform_remote_state" "aws" {
  backend = "s3"

  config = {
    bucket  = "homelab-elmstreet79-terraform-state"
    key     = "homelab/aws/terraform.tfstate"
    region  = "eu-central-1"
    profile = "homelab"
  }
}

data "cloudflare_zone" "this" {
  for_each = var.sites

  filter = {
    name = each.key
  }
}
