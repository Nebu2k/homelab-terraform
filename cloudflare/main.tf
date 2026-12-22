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
  arn = "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/terraform/cloudflare"
}

provider "cloudflare" {
  api_token = ephemeral.aws_ssm_parameter.credential.value
}
