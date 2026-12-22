output "aws_config" {
  description = "Profile for ~/.aws/config"
  value       = <<-EOT

    [sso-session homelab]
    sso_start_url = https://${local.identity_store_id}.awsapps.com/start
    sso_region = eu-central-1
    sso_registration_scopes = sso:account:access

    [profile homelab]
    sso_session = homelab
    sso_account_id = ${local.account_id}
    sso_role_name = ${aws_ssoadmin_permission_set.terraform.name}
    region = eu-central-1
  EOT
}
