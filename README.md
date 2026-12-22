# Homelab Terraform

Infrastructure as Code for the parts of my homelab that live *outside* the
Kubernetes cluster: the Proxmox guests next to it, the networks and firewall
around it, the public DNS that points at it, the DNS and mail of the website
zones, the AWS side of its offsite backups, and the ArgoCD release that
bootstraps it.

The cluster itself is a separate repo, [kubernetes-homelab](https://github.com/Nebu2k/kubernetes-homelab),
managed via GitOps with ArgoCD. Everything here is applied by hand from a
workstation. Renovate keeps the providers current and merges minors and patches
once `.github/workflows/validate.yml` (fmt, init against the lock files,
validate) is green; a merge only changes what the next apply uses.

## Stacks

Seven independent root modules, each with its own state file.

| Stack | Manages | Provider |
| ----- | ------- | -------- |
| [`proxmox/`](proxmox/) | The Talos control plane VM and the Blocky LXC on the Proxmox host | `bpg/proxmox` |
| [`unifi/`](unifi/) | Networks, WAN, WLAN, firewall, port forwards and DHCP reservations on the UniFi gateway | `ubiquiti-community/unifi` |
| [`cloudflare/`](cloudflare/) | Public DNS records for the exposed services | `cloudflare/cloudflare` |
| [`websites/`](websites/) | Redirects and mail records of the five website zones | `cloudflare/cloudflare` |
| [`aws/`](aws/) | S3 buckets, IAM users and the SES identity | `hashicorp/aws` |
| [`aws-bootstrap/`](aws-bootstrap/) | The rights of the Terraform user and its Identity Center login; the only stack applied as admin | `hashicorp/aws` |
| [`argocd-talos/`](argocd-talos/) | The one-time ArgoCD install that bootstraps the cluster | `hashicorp/helm` |

Only `websites` depends on another stack: it reads the DKIM tokens of the
seb-it.com SES identity from the `aws` state through `terraform_remote_state`,
so `aws` has to be applied first.

State lives in a versioned S3 bucket, one key per stack
(`homelab/<stack>/terraform.tfstate`), locked with native S3 conditional writes
(`use_lockfile`, no DynamoDB table). The bucket is created by hand; only its
retention is managed here, in `aws/s3-terraform-state.tf`: superseded versions
are purged after 90 days, the newest 10 per stack always stay.

`.terraform.lock.hcl` is committed, one per stack. The version ranges in
`required_providers` are wide, so the lock file is what pins the actual provider
version. The files carry `darwin_arm64` hashes only; add a platform with
`terraform providers lock -platform=linux_amd64` before applying from anywhere
else.

## Usage

```bash
aws sso login --profile homelab
cd aws          # or cloudflare, websites, proxmox, unifi, argocd-talos
terraform init
terraform plan
terraform apply
```

Credentials are not in the repo:

* **AWS**: the Identity Center login behind the profile `homelab`, set up in
  [`aws-bootstrap/`](aws-bootstrap/README.md). It backs the S3 state backend of
  every stack as well. Only `aws-bootstrap` itself runs as admin.
* **Proxmox / Cloudflare / UniFi**: one SecureString per stack in the Parameter
  Store, `/terraform/<stack>`. Read as an ephemeral resource, so it is in
  neither the plan nor the state. `aws-bootstrap/README.md` says how to write a
  new value.
* **Private values**: only `unifi` has any. Its `terraform.tfvars` is gitignored
  and a link into a private repo (see its `.example` file).
* **Talos cluster**: no credential. `argocd-talos/` reads the kubeconfig under
  `kubernetes-homelab/talos/clusterconfig/`.

## proxmox/

Two guests. The Talos control plane VM, cloned from a `nocloud` image pulled
from the Image Factory; the cluster's two other control plane nodes run on bare
metal and are not part of this stack. And the Blocky LXC, the second resolver of
the house: Alpine template, config snippets and provisioning script all in the
stack, so it comes back from nothing. It covers the cluster instance
complementarily, one resolver in one place would be a single point of failure
for every client in the house.

Talos deliberately does not go through a VM module. It has no shell, no package
manager and no user accounts, so there is nothing for cloud-init to do. The node
configuration is a machine config under `kubernetes-homelab/talos/`, applied
with `talosctl`.

The VM has an RTL-SDR stick passed through by vendor/product ID, and `readsb` is
pinned to it by `nodeSelector`. Memory and disk sizing are documented in
[`variables.tf`](proxmox/variables.tf); both have constraints attached, and
changing memory requires stopping the VM.

[`dr-probe.tf`](proxmox/dr-probe.tf) adds an isolated throwaway VM for the disaster
recovery drill. It is off by default: `-var dr_probe=true` builds it, a plain
apply removes it. The runbook is
[`talos/RECOVERY.md`](https://github.com/Nebu2k/kubernetes-homelab/blob/main/talos/RECOVERY.md).

## unifi/

What was configured on purpose on the gateway: the three networks, the WAN, the
WLAN, firewall policies and their groups, port forwards, DHCP reservations, the
gateway ports of the guest VLANs, the WireGuard clients and a few site settings.

The two guest VLANs are separated by the `network_isolation` flag alone, every
network sits in the Internal zone. [`firewall.tf`](unifi/firewall.tf) holds the
exceptions as one table, built so that the two mistakes the UI lets through
(destination in the wrong zone, service port on the source side) cannot be
written down.

**What is public and what is not.** Structure and private addresses are in the
repo, nothing here depends on them being secret. Whatever names a person or a
device, or helps to find the house, sits in `terraform.tfvars`: network names,
SSID, MAC addresses, the ISP login, VPN clients, honeypots. Those variables have
no default, so a missing file stops the plan instead of planning every
reservation away. The WLAN and PPPoE passwords are in neither place, the
provider leaves them alone as long as no argument sets them.

**What stays in the UI**, each for a reason in the provider:

* The WireGuard server: a write without its private key generates a new one and
  locks every client out.
* DynDNS: the password would land in the state, and the next plan clears it.
* Access points and the switch: any change rewrites the whole radio table.

A read-only UniFi account is enough for `plan`, which makes it a drift check;
`apply` needs one that may write. Policy order cannot be managed, the provider
only reads `index`. It does not matter as long as every custom policy is an
ALLOW.

## cloudflare/

The exposure model is one variable:

```hcl
public_hosts = ["homeassistant", "plex"]
```

Each entry becomes a `CNAME <host> -> <dyndns target>`, DNS-only, never proxied.
The DynDNS name tracks the home IP, a single 80/443 port-forward reaches Traefik,
and Traefik routes by Host header and terminates TLS with a Let's Encrypt
wildcard certificate. Because a CNAME inherits both A and AAAA of its target,
public access is dual-stack.

Anything *not* in that list has no public record at all and resolves only
internally, through a split-horizon wildcard that rewrites `*.<domain>` to
Traefik. Making a service public is a one-line diff, and so is taking it off the
internet again.

The apex and `www` are deliberately absent: both are custom domains of the
`elmstreet79-de` Worker, and wrangler refuses to deploy over a record it did not
create. Their mail records live in the `websites` stack.

## aws/

Offsite backups for five consumers, one bucket each, all in `eu-central-1`, all
with public access blocked, SSE-S3 (AES256) and lifecycle rules:

| Bucket | Contents | Versioning | Retention |
| ------ | -------- | ---------- | --------- |
| `homelab-etcd-snapshots-*` | etcd snapshots from the three control plane nodes | Enabled | lifecycle 7 days, noncurrent 1 day |
| `homelab-teslamate-backup` | `pg_dump` of the Teslamate database | Enabled | `daily/` 30 days, `monthly/` 365 days |
| `homelab-mealie-backup` | ZIPs from Mealie's built-in backup (database and recipe images) | Enabled | `daily/` 30 days, `monthly/` 365 days |
| `homelab-homeassistent-*` | Home Assistant backup tars | Enabled | HA drives its own depth, monthly archive 180 days, noncurrent 14 days |
| `homelab-paperless-backup` | paperless-ngx `document_exporter` output | Enabled | none, multipart abort only |

The etcd snapshots are uploaded by three CronJobs in
`kubernetes-homelab/manifests/etcd-backup/`, one per control plane node, twice a
day. Talos does not upload snapshots itself, it only hands them out over its
API.

### Two properties worth knowing before changing anything here

**One IAM user per consumer, not one shared key.** They need different rights:
only Home Assistant gets `DeleteObject`, because it runs its own retention. None
of them gets `DeleteObjectVersion`. On the versioned buckets that is what makes
versioning worth something: a compromised cluster can hide a backup behind a
delete marker, but it cannot destroy it.

**Every access key is a Terraform resource**, the eight backup and alert
consumers in `iam-access-keys.tf` and the SES sender alongside its identity. The price is that both halves of each key sit in the state, and
because the state bucket is versioned, a rotated secret stays in superseded
versions until the lifecycle rule purges them. What it buys is one place that
says which key is current and where it belongs. `terraform output -json
backup_consumer_secrets` is what fills the `*-unsealed.yaml` files before
`kubeseal`; the Home Assistant backup integration is the one consumer whose key
is typed in by hand instead.

Rotating one consumer is `terraform apply -replace=aws_iam_access_key.<name>`.
That deletes the old key in the same apply, so reseal right after: every
consumer is a CronJob or a retrying sidecar, so the gap costs a run at most, but
it should not land in a backup window.

The policies of the Terraform user are in a stack of their own,
[`aws-bootstrap/`](aws-bootstrap/): it cannot grant itself its own permissions,
so an admin applies them.

The `outputs.tf` here prints the retention state of every bucket and which
Kubernetes secret each IAM user's key belongs in.

### Two more things this stack owns

The **SNS topic** the cluster's Alertmanager publishes into, mail subscription
included. It is the only alert path in the homelab, Gatus and Grafana
deliberately do not notify on their own.

The **permissions boundary** every `homelab-*` user carries. It is what keeps a
leaked `terraform-homelab` key from becoming an account takeover, and it is a
third place to touch when a consumer is added, next to the user policy here and
the SealedSecret in `kubernetes-homelab`. A bucket missing from the boundary
answers `AccessDenied` while the user policy looks perfectly correct.

### SES

One domain sends through SES in `eu-west-1`, with Easy DKIM and a custom MAIL
FROM: seb-it.com for the mail client, because Cloudflare Email Routing only
forwards and cannot send. The matching DNS records live in the `websites` stack.

Its access key sits next to the identity rather than in `iam-access-keys.tf`,
because it is not a plain key: SMTP does not take the secret key but an HMAC of
it over the region, and Terraform is the only thing here that derives it; the
SES console would instead create an IAM user of its own. The alias
`aws.ireland` on those resources is what decides the region of that HMAC, IAM
being global does not change it.

## websites/

The five website zones: the canonical host redirect per zone and the mail
records of all of them. It deploys nothing, every site ships itself with
`wrangler` from its own repo, and the custom domains stay in that repo's
`wrangler.jsonc`. The token needs more than the obvious scopes, and existing
redirect rules have to be imported instead of applied over. Both are written up
in [`websites/README.md`](websites/README.md).

## argocd-talos/

A single `helm_release` for ArgoCD, for the bootstrap only. It takes the chart
version from `kubernetes-homelab/apps/argocd.yaml` and the values from
`kubernetes-homelab/manifests/argocd/values.yaml`, so it installs exactly what
the `argocd` Application then takes over. From there ArgoCD manages itself and
the release has `ignore_changes = all`: an apply never rolls it back.

The target cluster is decided by `var.kubeconfig_path`; that file can only reach
the Talos cluster.

The root Application is not applied here: a `kubernetes_manifest` needs its CRD
at plan time, and the `Application` CRD only exists once this release is
installed. The `next_step` output prints the `kubectl apply` that closes the
loop.
