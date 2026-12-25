include "root" {
  path = find_in_parent_folders("root.hcl") # finds projects/agentic-devops-platform/root.hcl
}

terraform {
  source = "../../../modules//ecr" # ecr → core → live → agentic-devops-platform/modules
}

# Persistent on purpose (~$0.05/month): an image must exist BEFORE a session cluster
# starts, so the nodes have something to pull. A per-session registry would mean
# rebuilding every image at every session start.
inputs = {
  name_prefix  = "adp"                # repos become adp/<name>
  # Images and Helm charts (OCI artifacts) share the module: same lifecycle, scan,
  # encryption and push role. Charts live under charts/ so names never clash with images.
  repositories = ["session-operator", "charts/session-operator"]

  push_role_name = "adp-image-push"
  # The APP repo (buildwithlaks), not this infra repo: that's where images are built.
  # From: gh api repos/laxmikanth80/buildwithlaks/actions/oidc/customization/sub
  github_repo_subject = "laxmikanth80@40916813/buildwithlaks@1483691063"
  github_branch       = "main"

  # keep_last_images: module default (15) is fine; set it here only to change it.
}
