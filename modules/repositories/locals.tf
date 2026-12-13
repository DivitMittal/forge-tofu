locals {
  # Repos map is passed in from the root module so that import blocks
  # (which Terraform only allows in the root) can reference the same data.
  repos = var.repos

  active_repos   = { for k, v in local.repos : k => v if !try(v.archived, false) }
  archived_repos = { for k, v in local.repos : k => v if try(v.archived, false) }
}
