# buildwithlaks-infra
Terraform + Terragrunt (and Ansible) for all buildwithlaks.com projects.
Each project folder has its own root.hcl and is built and destroyed independently.
`account/` holds resources that exist once per AWS account and is never destroyed.
