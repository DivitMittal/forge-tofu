# ---------------------------------------------------------------------------
# Import all existing repos into state without destroying and re-creating them.
# Requires Terraform >= 1.7 (for_each import blocks).
# Run once: terragrunt plan  — Terraform shows a read-only import plan.
# Then:     terragrunt apply — state is populated, no resources recreated.
# ---------------------------------------------------------------------------
import {
  # Only import repos that pre-existed Terraform. Repos with existing = false
  # are created fresh by Terraform and need no import. A repo with
  # `renamed_from` is imported under its current GitHub name; `name = each.key`
  # then renames it in place on apply.
  for_each = { for k, v in local.repos : k => v if try(v.existing, true) && !try(v.archived, false) }
  to       = module.repositories.github_repository.repos[each.key]
  id       = try(each.value.renamed_from, each.key)
}

import {
  for_each = { for k, v in local.repos : k => v if try(v.existing, true) && try(v.archived, false) }
  to       = module.repositories.github_repository.archived[each.key]
  id       = each.key
}

# Archived repos moved to an ignore-all resource so read-only settings never drift.
moved {
  from = module.repositories.github_repository.repos["kanata-service"]
  to   = module.repositories.github_repository.archived["kanata-service"]
}
moved {
  from = module.repositories.github_repository.repos["sync-android"]
  to   = module.repositories.github_repository.archived["sync-android"]
}
moved {
  from = module.repositories.github_repository.repos["sync-macOS"]
  to   = module.repositories.github_repository.archived["sync-macOS"]
}
moved {
  from = module.repositories.github_repository.repos["git-fun"]
  to   = module.repositories.github_repository.archived["git-fun"]
}
moved {
  from = module.repositories.github_repository.repos["employee-management"]
  to   = module.repositories.github_repository.archived["employee-management"]
}
moved {
  from = module.repositories.github_repository.repos["Hulk"]
  to   = module.repositories.github_repository.archived["Hulk"]
}
moved {
  from = module.repositories.github_repository.repos["playbooks-4-windows"]
  to   = module.repositories.github_repository.archived["playbooks-4-windows"]
}
moved {
  from = module.repositories.github_repository.repos["professionalstay-site"]
  to   = module.repositories.github_repository.archived["professionalstay-site"]
}
moved {
  from = module.repositories.github_repository.repos["Lagrangian-Reconstruction"]
  to   = module.repositories.github_repository.archived["Lagrangian-Reconstruction"]
}

# ---------------------------------------------------------------------------
# Import existing GitHub Actions environments before managing their secrets.
# ---------------------------------------------------------------------------
locals {
  actions_environment_import_ids = merge(concat([{}], [
    for repo, environments in try(local.actions_environments, {}) : {
      for environment, config in environments : "${repo}:${environment}" => "${repo}:${environment}"
      if try(config.existing, true)
    }
  ])...)
}

import {
  for_each = local.actions_environment_import_ids
  to       = module.actions_environments.github_repository_environment.environments[each.key]
  id       = each.value
}

# Variables listed in `existing_variables` are adopted too, but only once they
# are also declared in `variables`: an import needs a matching resource.
locals {
  actions_environment_variable_import_ids = merge(concat([{}], flatten([
    for repo, environments in try(local.actions_environments, {}) : [
      for environment, config in environments : {
        for name in try(config.existing_variables, []) : "${repo}:${environment}:${name}" => "${repo}:${environment}:${name}"
        if contains(keys(try(config.variables, {})), name)
      }
    ]
  ]))...)
}

import {
  for_each = local.actions_environment_variable_import_ids
  to       = module.actions_environments.github_actions_environment_variable.variables[each.key]
  id       = each.value
}

# ---------------------------------------------------------------------------
# infra-nixCfg rename: repo previously tracked as "OS-nixCfg". Without this,
# Terraform sees a for_each key change as destroy+create instead of the
# in-place `name` update the GitHub provider actually supports.
# ---------------------------------------------------------------------------
moved {
  from = module.repositories.github_repository.repos["OS-nixCfg"]
  to   = module.repositories.github_repository.repos["infra-nixCfg"]
}

moved {
  from = module.repositories.github_repository.repos["AudioResSwitcher-Raycast"]
  to   = module.repositories.github_repository.repos["AudioResSwitcher-Launcher"]
}

moved {
  from = module.repositories.github_workflow_repository_permissions.repos["AudioResSwitcher-Raycast"]
  to   = module.repositories.github_workflow_repository_permissions.repos["AudioResSwitcher-Launcher"]
}

moved {
  from = module.repositories.github_repository.repos["hammerspoon-nix"]
  to   = module.repositories.github_repository.repos["TLTR-userspace"]
}

moved {
  from = module.repositories.github_workflow_repository_permissions.repos["hammerspoon-nix"]
  to   = module.repositories.github_workflow_repository_permissions.repos["TLTR-userspace"]
}

# ---------------------------------------------------------------------------
# Modules
# ---------------------------------------------------------------------------
module "repositories" {
  source = "../../modules/repositories"
  repos  = local.repos
}

module "actions_environments" {
  source = "../../modules/actions-environments"

  environments  = try(local.actions_environments, {})
  secret_values = var.github_actions_secret_values

  depends_on = [module.repositories]
}
