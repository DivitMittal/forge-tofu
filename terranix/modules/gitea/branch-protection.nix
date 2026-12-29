## Gitea / Codeberg branch protection rules (flattened from modules/branch-protection-gitea).
##
## gitea_repository_branch_protection addresses the repo by username+name
## directly rather than a resource ID, so `depends_on` ensures the repo exists
## first. `enable_push = false` blocks all direct pushes (including force-pushes).
{
  config,
  lib,
  ...
}: {
  locals.protected_branches = lib.mkDefault {};

  resource.gitea_repository_branch_protection.active_repos = {
    for_each = "\${local.protected_branches}";

    username = config.forge.gitea.owner;
    name = "\${each.key}";
    rule_name = "\${each.value.branch}";

    enable_push = false;
    depends_on = ["gitea_repository.repos"];
  };

  moved = [
    {
      from = "module.branch_protection.gitea_repository_branch_protection.active_repos";
      to = "gitea_repository_branch_protection.active_repos";
    }
  ];

  output.protected_branch_rules = {
    description = "Applied branch protection patterns keyed by repo.";
    value = "\${{ for k, r in gitea_repository_branch_protection.active_repos : k => r.rule_name }}";
  };
}
