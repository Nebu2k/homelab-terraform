# A leaked terraform-homelab key must not become an account takeover. These
# simulations run with every plan and warn as soon as one of the locks opens.

locals {
  terraform_user_arn = "arn:aws:iam::${local.account_id}:user/terraform-homelab"
  consumer_user_arn  = "arn:aws:iam::${local.account_id}:user/homelab-mealie-backup"
  consumer_policy    = "arn:aws:iam::${local.account_id}:policy/homelab/anything"
}

check "escalation_is_denied" {
  data "aws_iam_principal_policy_simulation" "escalation" {
    policy_source_arn = local.terraform_user_arn
    action_names      = ["iam:CreateUser", "iam:AttachUserPolicy", "iam:DeleteUserPermissionsBoundary"]
    resource_arns     = [local.consumer_user_arn]

    context {
      key    = "iam:PolicyARN"
      type   = "string"
      values = [local.consumer_policy]
    }

    depends_on = [aws_iam_policy.this, aws_iam_user_policy_attachments_exclusive.terraform_homelab]
  }

  assert {
    condition     = alltrue([for r in data.aws_iam_principal_policy_simulation.escalation.results : !r.allowed])
    error_message = "terraform-homelab can create or widen a user without the boundary."
  }
}

check "consumers_can_be_managed" {
  data "aws_iam_principal_policy_simulation" "with_boundary" {
    policy_source_arn = local.terraform_user_arn
    action_names      = ["iam:CreateUser", "iam:AttachUserPolicy"]
    resource_arns     = [local.consumer_user_arn]

    context {
      key    = "iam:PolicyARN"
      type   = "string"
      values = [local.consumer_policy]
    }

    context {
      key    = "iam:PermissionsBoundary"
      type   = "string"
      values = [aws_iam_policy.this["homelab-consumer-boundary"].arn]
    }

    depends_on = [aws_iam_policy.this, aws_iam_user_policy_attachments_exclusive.terraform_homelab]
  }

  assert {
    condition     = data.aws_iam_principal_policy_simulation.with_boundary.all_allowed
    error_message = "terraform-homelab can no longer create homelab-* users with the boundary."
  }
}

check "foreign_data_is_out_of_reach" {
  data "aws_iam_principal_policy_simulation" "backup_objects" {
    policy_source_arn = local.terraform_user_arn
    action_names      = ["s3:GetObject", "s3:DeleteObject"]
    resource_arns     = ["arn:aws:s3:::homelab-etcd-snapshots-elmstreet79/snapshot.db"]

    depends_on = [aws_iam_policy.this, aws_iam_user_policy_attachments_exclusive.terraform_homelab]
  }

  assert {
    condition     = alltrue([for r in data.aws_iam_principal_policy_simulation.backup_objects.results : !r.allowed])
    error_message = "terraform-homelab can read or delete backup objects."
  }
}

check "foreign_buckets_are_out_of_reach" {
  data "aws_iam_principal_policy_simulation" "foreign_bucket" {
    policy_source_arn = local.terraform_user_arn
    action_names      = ["s3:DeleteBucket", "s3:ListBucket"]
    resource_arns     = ["arn:aws:s3:::haushelden-wordpress-backup"]

    depends_on = [aws_iam_policy.this, aws_iam_user_policy_attachments_exclusive.terraform_homelab]
  }

  assert {
    condition     = alltrue([for r in data.aws_iam_principal_policy_simulation.foreign_bucket.results : !r.allowed])
    error_message = "terraform-homelab can reach a bucket it does not manage."
  }
}

check "bootstrap_state_is_read_only" {
  data "aws_iam_principal_policy_simulation" "bootstrap_state" {
    policy_source_arn = local.terraform_user_arn
    action_names      = ["s3:PutObject", "s3:DeleteObject"]
    resource_arns     = ["arn:aws:s3:::homelab-elmstreet79-terraform-state/homelab/aws-bootstrap/terraform.tfstate"]

    depends_on = [aws_iam_policy.this, aws_iam_user_policy_attachments_exclusive.terraform_homelab]
  }

  assert {
    condition     = alltrue([for r in data.aws_iam_principal_policy_simulation.bootstrap_state.results : !r.allowed])
    error_message = "terraform-homelab can rewrite the state that an admin applies."
  }
}
