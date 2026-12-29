## GitHub branch protection rules (flattened from modules/branch-protection).
{lib, ...}: {
  locals.protected_branches = lib.mkDefault {};

  resource.github_branch_protection.active_repos = {
    for_each = "\${local.protected_branches}";

    repository_id = "\${merge(github_repository.repos, github_repository.archived)[each.key].node_id}";
    pattern = "\${each.value.branch}";

    enforce_admins = false;
    required_linear_history = true;
    require_conversation_resolution = true;
    allows_force_pushes = false;
    allows_deletions = false;
  };

  moved = [
    {
      from = "module.branch_protection.github_branch_protection.active_repos";
      to = "github_branch_protection.active_repos";
    }
  ];
}
