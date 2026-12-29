## GitLab branch protection rules (flattened from modules/branch-protection-gitlab).
##
## GitLab's branch protection model is role-based (`push_access_level` /
## `merge_access_level`) rather than a boolean; `maintainer` is the closest
## equivalent to "trusted contributors only" for a solo/small org.
{lib, ...}: {
  locals.protected_branches = lib.mkDefault {};

  resource.gitlab_branch_protection.active_repos = {
    for_each = "\${local.protected_branches}";

    project = "\${gitlab_project.repos[each.key].id}";
    branch = "\${each.value.branch}";

    push_access_level = "maintainer";
    merge_access_level = "maintainer";

    # Prevent force-pushes to the default branch.
    allow_force_push = false;
  };

  moved = [
    {
      from = "module.branch_protection.gitlab_branch_protection.active_repos";
      to = "gitlab_branch_protection.active_repos";
    }
  ];

  output.protected_branch_rules = {
    description = "Applied branch protection patterns keyed by repo.";
    value = "\${{ for k, r in gitlab_branch_protection.active_repos : k => r.branch }}";
  };
}
