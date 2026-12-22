# The login behind "aws sso login". A user of its own without any admin role:
# after the login every program on the workstation can use all roles this user
# has, so an admin must never be the one signing in there.

data "aws_ssoadmin_instances" "this" {}

locals {
  sso_instance_arn  = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)
}

# No API sets a password. It is generated once in the console, see README.md.
resource "aws_identitystore_user" "terraform" {
  identity_store_id = local.identity_store_id
  user_name         = "homelab-terraform"
  display_name      = "Homelab Terraform"

  name {
    given_name  = "Homelab"
    family_name = "Terraform"
  }
}

resource "aws_ssoadmin_permission_set" "terraform" {
  instance_arn     = local.sso_instance_arn
  name             = "terraform"
  description      = "Runs the homelab-terraform stacks"
  session_duration = "PT8H"
}

resource "aws_ssoadmin_customer_managed_policy_attachment" "terraform" {
  for_each = toset([
    "terraform-homelab-iam",
    "terraform-homelab-storage",
    "terraform-homelab-secrets",
  ])

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.terraform.arn

  customer_managed_policy_reference {
    name = aws_iam_policy.this[each.key].name
    path = aws_iam_policy.this[each.key].path
  }
}

resource "aws_ssoadmin_account_assignment" "terraform" {
  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.terraform.arn

  principal_type = "USER"
  principal_id   = aws_identitystore_user.terraform.user_id

  target_type = "AWS_ACCOUNT"
  target_id   = local.account_id

  # The assignment provisions the role, which needs the policies attached.
  depends_on = [aws_ssoadmin_customer_managed_policy_attachment.terraform]
}
