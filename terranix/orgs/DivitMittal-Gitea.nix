## Terranix unit for the DivitMittal account on gitea.com (Gitea's own hosted
## instance — distinct from Codeberg, which is a separate Gitea instance at
## codeberg.org).
## Compiles to `orgs/DivitMittal-Gitea/config.tf.json`.
##
## Schema (per repo): description, visibility (delete_branch_on_merge is N/A).
## Optional: archived, has_issues, homepage_url, existing. Same shape as the
## GitHub unit (terranix/orgs/DivitMittal.nix), minus `topics` — the
## go-gitea/gitea provider has no topics attribute on gitea_repository, so any
## `topics` entries here are ignored.
##
## Empty scaffold — populate `locals.repos` once real gitea.com repos exist
## under this account, then run:
##   ./scripts/with-forge-token DivitMittal-Gitea tofu -chdir=orgs/DivitMittal-Gitea plan
{
  imports = [
    ../lib
    ../modules/gitea
  ];

  forge = {
    unit.name = "DivitMittal-Gitea";
    providers.gitea = {
      enable = true;
      baseUrl = "https://gitea.com";
    };
    gitea.owner = "DivitMittal";
  };

  locals = {
    repos = {};
    protected_branches = {};
  };
}
