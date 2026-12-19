# Security Policy

This repository is the Terraform configuration around a private homelab. It is
not software for others to install, so there are no supported versions,
releases or security patches.

## Reporting a vulnerability

Please do not open a public issue. Report it privately through GitHub instead:
[Report a vulnerability](https://github.com/Nebu2k/homelab-terraform/security/advisories/new).

Worth reporting:

- credentials, tokens or keys committed to the repository (the Terraform state
  lives in S3 and is not part of it)
- DNS, firewall or Proxmox configuration that exposes something that should
  not be reachable
- AWS IAM permissions or bucket settings that grant more access than intended

Vulnerabilities in the Terraform providers themselves belong with their
maintainers.

## What to expect

This is a one-person hobby project without a bug bounty. I read every report
and fix confirmed issues as soon as I can.
