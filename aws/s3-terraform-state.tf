# The bucket itself is created by hand, every stack's backend depends on it.
# Only its retention is managed here.
#
# States hold secrets (iam-access-keys.tf), so old versions must not pile up.
# Both conditions have to be met before a version is purged: more than
# terraform_state_newer_versions newer ones exist, and it has been noncurrent
# for terraform_state_noncurrent_days. The current state is never touched.
resource "aws_s3_bucket_lifecycle_configuration" "terraform_state" {
  bucket = var.terraform_state_bucket

  rule {
    id     = "cleanup-noncurrent-and-markers"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days           = var.terraform_state_noncurrent_days
      newer_noncurrent_versions = var.terraform_state_newer_versions
    }

    expiration {
      expired_object_delete_marker = true
    }
  }
}
