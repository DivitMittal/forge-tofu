## Terranix unit for the DivitMittal SourceHut (sr.ht) account.
## Compiles to `orgs/DivitMittal-Sourcehut/config.tf.json`.
##
## Schema (per repo): description, visibility ("public", "unlisted", or
## "private"). That's the entire sourcehut_repository surface — no topics,
## no archived flag, no delete_branch_on_merge, no has_issues; those fields
## from the other forges' units don't apply here and are ignored if present.
##
## SourceHut has no branch-protection API exposed by the wombelix/sourcehut
## provider, so there's no `locals.protected_branches` here.
##
## Empty scaffold — populate `locals.repos` once real repos exist under this
## account, then run:
##   ./scripts/with-forge-token DivitMittal-Sourcehut tofu -chdir=orgs/DivitMittal-Sourcehut plan
{
  imports = [
    ../lib
    ../modules/sourcehut
  ];

  forge = {
    unit.name = "DivitMittal-Sourcehut";
    providers.sourcehut.enable = true;
    sourcehut.owner = "divmit"; # SourceHut username, without the leading ~
  };

  locals = {
    repos = {};
  };
}
