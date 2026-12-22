variable "aws_region" {
  description = "AWS region of the backup buckets"
  type        = string
  default     = "eu-central-1"
}

variable "paperless_bucket" {
  description = "Bucket holding the paperless-ngx document_exporter state"
  type        = string
  default     = "homelab-paperless-backup-elmstreet79"
}

# Object Lock is only settable at bucket creation, so this retention cannot be
# introduced later without a new bucket. GOVERNANCE, not COMPLIANCE: a bypass
# stays possible for an admin holding s3:BypassGovernanceRetention.
#
# The clock runs from PutObject, not from the last sync. The sidecar uploads
# only what changed and document_exporter keeps the old mtimes, so a document
# written once is never touched again; a short retention would leave exactly
# the old originals unprotected. Hence a span that outlives them.
variable "paperless_object_lock_days" {
  description = "Default retention every new object in the paperless bucket receives"
  type        = number
  default     = 3650
}

variable "home_assistant_bucket" {
  description = "Bucket holding the Home Assistant backup tars"
  type        = string
  default     = "homelab-homeassistent-elmstreet79"
}

variable "teslamate_bucket" {
  description = "Bucket holding the pg_dump states of the Teslamate database"
  type        = string
  default     = "homelab-teslamate-backup"
}

# Prefix and lifecycle rule belong together, a change happens in exactly this
# place. The keys are assigned by the CronJob in
# kubernetes-homelab/manifests/teslamate/backup-cronjob.yaml.
variable "teslamate_daily_prefix" {
  description = "Key prefix of the daily Teslamate dumps"
  type        = string
  default     = "daily/"
}

variable "teslamate_monthly_prefix" {
  description = "Key prefix of the monthly Teslamate dumps"
  type        = string
  default     = "monthly/"
}

variable "teslamate_daily_days" {
  description = "Retention of the daily Teslamate dumps"
  type        = number
  default     = 30
}

variable "teslamate_monthly_days" {
  description = "Retention of the monthly Teslamate dumps"
  type        = number
  default     = 365
}

# One key per day and per month, so nothing is overwritten and the only
# noncurrent versions are the ones the expiration rules tombstone.
variable "teslamate_noncurrent_days" {
  description = "Grace period before a tombstoned Teslamate version is purged"
  type        = number
  default     = 1
}

variable "etcd_snapshots_bucket" {
  description = "Bucket holding the etcd snapshots of the three control plane nodes"
  type        = string
  default     = "homelab-etcd-snapshots-elmstreet79"
}

variable "etcd_snapshot_days" {
  description = "Retention of the etcd snapshots in S3"
  type        = number
  default     = 7
}

# The snapshot names carry a timestamp and are never overwritten, so the only
# noncurrent versions are the ones the expiration rule tombstones. Billed
# lifetime is etcd_snapshot_days plus this value, hence the short grace period.
variable "etcd_snapshot_noncurrent_days" {
  description = "Grace period before a tombstoned etcd snapshot version is purged"
  type        = number
  default     = 1
}

variable "terraform_state_bucket" {
  description = "Bucket holding the state of every stack, created by hand"
  type        = string
  default     = "homelab-elmstreet79-terraform-state"
}

variable "terraform_state_noncurrent_days" {
  description = "Minimum age before a superseded state version is purged"
  type        = number
  default     = 90
}

variable "terraform_state_newer_versions" {
  description = "Superseded state versions kept per stack regardless of age"
  type        = number
  default     = 10
}

variable "multipart_abort_days" {
  description = "Age at which aborted multipart uploads are discarded"
  type        = number
  default     = 7
}

variable "home_assistant_archive_days" {
  description = "Retention of the monthly HA archive states"
  type        = number
  default     = 180
}

# The window to restore after HA's key wiped the bucket. The backup monitor
# alerts after 36 hours without a fresh tar.
variable "home_assistant_noncurrent_days" {
  description = "How long a deleted or overwritten HA backup stays recoverable"
  type        = number
  default     = 14
}

# The key in the bucket comes from the backup name Home Assistant assigns on
# creation: a manual backup called "Monthly" lands as
# "Monthly_<date>_<time>_<ms>.tar" (+ .metadata.json) in the bucket root. If
# the name changes in the automation, this value has to follow, or the
# lifecycle rule of the monthly archive stops matching.
variable "home_assistant_archive_prefix" {
  description = "Key prefix of the manual monthly HA backups, derived from their backup name"
  type        = string
  default     = "Monthly"
}

variable "mealie_bucket" {
  description = "Bucket holding the ZIPs from Mealie's built-in backup"
  type        = string
  default     = "homelab-mealie-backup"
}

variable "mealie_daily_prefix" {
  description = "Key prefix of the daily Mealie backups"
  type        = string
  default     = "daily/"
}

variable "mealie_monthly_prefix" {
  description = "Key prefix of the monthly Mealie backups"
  type        = string
  default     = "monthly/"
}

variable "mealie_daily_days" {
  description = "Retention of the daily Mealie backups"
  type        = number
  default     = 30
}

variable "mealie_monthly_days" {
  description = "Retention of the monthly Mealie backups"
  type        = number
  default     = 365
}

# Same as teslamate_noncurrent_days: unique keys, so this is only the grace
# period on the tombstones the expiration rules leave behind.
variable "mealie_noncurrent_days" {
  description = "Grace period before a tombstoned Mealie version is purged"
  type        = number
  default     = 1
}

variable "alerts_topic_name" {
  description = "SNS topic the Alertmanager publishes into"
  type        = string
  default     = "homelab"
}

# If the address changes, Terraform replaces the subscription and the new one
# is unconfirmed. See sns-alerts.tf.
variable "alerts_email" {
  description = "Recipient of the confirmed email subscription on the alert topic"
  type        = string
  default     = "alerts@elmstreet79.de"
}

variable "ses_region" {
  description = "Region of the SES identities, separate from the buckets"
  type        = string
  default     = "eu-west-1"
}


variable "budget_name" {
  description = "Name of the account-wide monthly cost budget"
  type        = string
  default     = "homelab-monthly"
}

# The account holds five small buckets plus SES and SNS, so the real bill is
# far below this. The point is not to sit close to it but to notice a tenfold
# change; a limit near the actual spend would fire on rounding.
variable "budget_limit_usd" {
  description = "Monthly cost limit the notifications are measured against"
  type        = string
  default     = "5"
}

variable "budget_actual_threshold_percent" {
  description = "Share of the limit at which already incurred spend alerts"
  type        = number
  default     = 80
}

variable "budget_forecast_threshold_percent" {
  description = "Share of the limit at which the month's projection alerts"
  type        = number
  default     = 100
}
