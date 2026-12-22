# The static key of terraform-homelab. No stack uses it, all of them sign in
# through Identity Center. Inactive instead of deleted: "Active" and an apply
# bring it back.
data "aws_iam_access_keys" "terraform_homelab" {
  user = "terraform-homelab"
}

import {
  to = aws_iam_access_key.terraform_homelab
  id = one(data.aws_iam_access_keys.terraform_homelab.access_keys).access_key_id
}

resource "aws_iam_access_key" "terraform_homelab" {
  user   = "terraform-homelab"
  status = "Inactive"
}
