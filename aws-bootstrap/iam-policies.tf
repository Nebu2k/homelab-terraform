# Path "/" on purpose: terraform-homelab may rewrite anything under
# policy/homelab/*, so a policy that bounds it cannot live there.
#
# The account id is not in the JSON files, this repo is public.
locals {
  policies = {
    homelab-consumer-boundary = "Permissions boundary for every homelab-* user: backup buckets and the alert topic, nothing else"
    terraform-homelab-iam     = null
    terraform-homelab-storage = null
    terraform-homelab-secrets = null
  }
}

resource "aws_iam_policy" "this" {
  for_each = local.policies

  name        = each.key
  path        = "/"
  description = each.value
  policy      = replace(file("${path.module}/policies/${each.key}.json"), "ACCOUNT_ID", local.account_id)

  # A new description replaces the policy, and these are attached everywhere.
  lifecycle {
    prevent_destroy = true
  }
}

# Exclusive: anything else attached to the user is detached on the next apply.
# terraform-homelab-secrets is missing on purpose, a static key never gets it.
resource "aws_iam_user_policy_attachments_exclusive" "terraform_homelab" {
  user_name = "terraform-homelab"
  policy_arns = [
    aws_iam_policy.this["terraform-homelab-iam"].arn,
    aws_iam_policy.this["terraform-homelab-storage"].arn,
  ]
}
