terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }
}

# "aws sso login --profile homelab", same as the S3 state backend of every
# stack. There is no terraform.tfvars here and no variable for key/secret.
provider "aws" {
  region  = var.aws_region
  profile = "homelab"
}

# SES sits in Ireland, everything else in Frankfurt. The region is part of the
# MAIL FROM MX record, so moving it would mean a DNS change on a working
# sender.
provider "aws" {
  alias   = "ireland"
  region  = var.ses_region
  profile = "homelab"
}
