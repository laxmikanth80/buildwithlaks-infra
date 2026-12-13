# buildwithlaks-infra

[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/laxmikanth80/buildwithlaks-infra/badge)](https://scorecard.dev/viewer/?uri=github.com/laxmikanth80/buildwithlaks-infra)

Terraform + Terragrunt (and Ansible) for all [buildwithlaks.com](https://buildwithlaks.com) projects.

## Layout
common.hcl          shared: region, state bucket, domain, default tags
account/            once-per-account resources, never destroyed
  live/dns          Route 53 zone (imported) + CAA, SPF, DMARC
  live/github-oidc  GitHub Actions OIDC provider
projects/
  portfolio/        buildwithlaks.com static site
    live/prod/site         ACM, private S3, CloudFront (OAC), headers, function, DNS
    live/prod/deploy-role  GitHub OIDC role: one bucket + one distribution
  agentic-devops-platform/ (in progress)
Each project has its own `root.hcl` and state prefix, so it can be built and destroyed on its own.

## buildwithlaks.com
- Private S3 bucket, readable only by one CloudFront distribution (Origin Access Control)
- ACM certificate, TLS 1.2+, HTTP/2 + HTTP/3, IPv6
- Security headers: HSTS, CSP, X-Frame-Options, Referrer-Policy, Permissions-Policy
- CloudFront Function: `www` → apex redirect, folder index rewrite
- Deployed from [buildwithlaks](https://github.com/laxmikanth80/buildwithlaks) by GitHub Actions over OIDC: no stored AWS keys; the role trusts only `main` via GitHub's immutable subject claim
- Cost: about $1/month

| Check | Grade |
|---|---|
| SSL Labs | A+ |
| securityheaders.com | A+ |
| Mozilla Observatory | A+ |

## Usage
```bash
aws sso login
cd projects/portfolio/live/prod/site && terragrunt plan
cd projects/portfolio/live && terragrunt run --all plan    # whole project, in dependency order
