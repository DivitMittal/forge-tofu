## Terranix unit for the DivitMittal GitLab namespace.
## Compiles to `orgs/DivitMittal-GitLab/config.tf.json`.
##
## Schema (per repo): description, visibility, topics, delete_branch_on_merge.
## Optional: archived, has_issues, existing. Same shape as the GitHub unit
## (terranix/orgs/DivitMittal.nix) — `visibility` accepts "public", "private",
## or GitLab's "internal"; `topics` and `delete_branch_on_merge` map onto
## gitlab_project's `topics` and `remove_source_branch_after_merge`.
##
## Empty scaffold — populate `locals.repos` once real GitLab projects exist
## under this namespace, then run:
##   ./scripts/with-forge-token DivitMittal-GitLab tofu -chdir=orgs/DivitMittal-GitLab plan
{
  imports = [
    ../lib
    ../modules/gitlab
  ];

  forge = {
    unit.name = "DivitMittal-GitLab";
    providers.gitlab.enable = true;

    # GitLab group namespace ID that owns these projects, once any exist.
    # Leave null to create projects under the authenticated user's personal
    # namespace instead of a group.
    gitlab.namespaceId = null;
  };

  locals = {
    repos = {};
    protected_branches = {};
  };
}
