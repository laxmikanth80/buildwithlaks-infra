# Security policy

## Reporting a vulnerability

Please **do not open a public issue** for security problems.

Report them privately through GitHub: **Security → Report a vulnerability**
on this repository. Reports are visible only to the maintainer.

Include what you found, where (file or resource), and how to reproduce it.
You can expect an acknowledgement within 7 days.

## Scope

This repository holds the Terraform/Terragrunt code and CI pipelines for
buildwithlaks.com. In scope: the IaC, the GitHub Actions workflows and the
scripts under `.github/`. The pipeline's own security gates are described in
the workflows (`infra-checks`, `codeql`, `scorecard`).
