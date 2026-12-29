## Terranix unit for the DivitMittal Codeberg account.
## Compiles to `orgs/DivitMittal-Codeberg/config.tf.json`.
##
## Schema (per repo): description, visibility (delete_branch_on_merge is N/A).
## Optional: archived, has_issues, homepage_url, existing. Same shape as the
## GitHub unit (terranix/orgs/DivitMittal.nix), minus `topics` — the
## go-gitea/gitea provider has no topics attribute on gitea_repository, so any
## `topics` entries here are ignored.
##
## Empty scaffold — populate `locals.repos` once real Codeberg repos exist
## under this account, then run:
##   ./scripts/with-forge-token DivitMittal-Codeberg tofu -chdir=orgs/DivitMittal-Codeberg plan
{
  imports = [
    ../lib
    ../modules/gitea
  ];

  forge = {
    unit.name = "DivitMittal-Codeberg";
    providers.gitea = {
      enable = true;
      baseUrl = "https://codeberg.org";
    };
    gitea.owner = "DivitMittal";
  };

  locals = {
    repos = {};
    protected_branches = {};
  };
}
