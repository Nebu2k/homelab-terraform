# aws-bootstrap

The rights of the Terraform user itself, and the login behind them. Every other
stack runs with what is defined here, so this is the only one that needs admin
credentials: nobody may grant themselves their own permissions.

| Policy | Purpose |
| --- | --- |
| `terraform-homelab-iam` | what the Terraform user may do to IAM, SNS and SES |
| `terraform-homelab-storage` | its S3 access, in place of `AmazonS3FullAccess` |
| `terraform-homelab-secrets` | reads the provider credentials under `/terraform/` in the Parameter Store; for the permission set only, never for the user with the static key |
| `homelab-consumer-boundary` | the ceiling on every `homelab-*` user |

All four are on path `/`, while everything the `aws` stack manages is on
`/homelab/`. The account id is not in the JSON files, this repo is public.

On top of that sits the Identity Center login: the user `homelab-terraform`,
the permission set `terraform` with three of the policies, and the assignment
to the account. The credentials of the other providers are in here too, because
that login may read them but not write them.

## Applying

Admin credentials come from the AWS access portal: sign in as an admin in a
private browser window, open the account, then **Access keys** next to
`AdministratorAccess`. In a normal window you would have to sign out first, and
that also ends the `homelab` login on the workstation. Paste the
environment variables of option 1 into a terminal of its own and close it
afterwards. They expire by themselves, and unlike an `aws sso login` as admin
they are not available to every other program on the machine.

```sh
terraform init
terraform apply
```

The checks in [`checks.tf`](checks.tf) run with every plan and warn when a
leaked Terraform key could become an account takeover.

## Setting up the login

Once, after the first apply:

1. No API sets a password. In Identity Center: **Users**, `homelab-terraform`,
   **Reset password**, generate a one-time password.
2. `terraform output -raw aws_config >> ~/.aws/config`
3. `aws sso login --profile homelab`, sign in as `homelab-terraform`, set the
   password and register MFA.

## Changing a provider credential

[`provider-credentials.tf`](provider-credentials.tf) holds one parameter per
stack. Raise the number of the stack, then hand the value in for one apply:

```sh
read -rs value
export TF_VAR_provider_credentials="{\"cloudflare\": \"$value\"}"
terraform apply
```

The value is write-only and never reaches the state. An apply without it leaves
every credential alone.

## Rules that are easy to get wrong

**Widen the boundary before handing out the permission.** A new consumer needs
its bucket in `homelab-consumer-boundary` first and its own policy in the `aws`
stack second. Forgetting the boundary answers `AccessDenied` while the user
policy looks perfectly correct.

**`homelab-*` is more than the users in `aws/iam-backup-consumers.tf`.** The SES
sender in `ses-mail.tf` carries the prefix too, which is why the boundary allows
`ses:SendRawEmail`.

**`terraform-homelab-storage` names buckets, not patterns.** A new bucket has to
be added here or `plan` fails on the first read. Its first statement lists only
bare bucket ARNs, so `s3:Get*` and `s3:Put*` cover bucket configuration while no
object action can match. Object access exists for the state bucket alone, minus
write access to the state of this stack: an admin applies it, so nobody else may
change it.

**The state lock is an S3 object**, `<key>.tflock` next to the state, so
`use_lockfile` needs nothing beyond the `StateObjects` statement.

**Scoping S3 does not make the backups safe from this key.** Terraform has to be
able to configure the buckets it manages, so `s3:PutLifecycleConfiguration` and
`s3:PutBucketVersioning` are in there. A lifecycle rule expiring everything
tomorrow does the damage that `DeleteObject` no longer can. Closing that means
Object Lock, not IAM.

**A policy description is final.** Changing it replaces the policy, so
`prevent_destroy` stops the plan instead.
