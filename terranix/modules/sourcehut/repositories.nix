## SourceHut repositories (flattened from modules/repositories-sourcehut).
##
## sourcehut_repository exposes only `name`, `description`, and `visibility`
## ("public", "unlisted", or "private"); repos always belong to the token's own
## account.
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.sourcehut;
  repos = config.locals.repos or {};
  reposMissingDescription = lib.attrNames (
    lib.filterAttrs (
      _: v:
        (v.description or null) == null || (v.description or "") == ""
    )
    repos
  );
in {
  options.forge.sourcehut = {
    owner = lib.mkOption {
      type = lib.types.str;
      description = "SourceHut username (without the leading ~) that owns the token. Used only to compute repo_urls.";
    };
  };

  config = {
    assertions = [
      {
        assertion = reposMissingDescription == [];
        message = "All active SourceHut repositories must have a non-empty description: ${lib.concatStringsSep ", " reposMissingDescription}";
      }
    ];

    locals.repos = lib.mkDefault {};

    resource.sourcehut_repository.repos = {
      for_each = "\${local.repos}";

      name = "\${each.key}";
      description = "\${each.value.description}";
      visibility = "\${each.value.visibility}";

      lifecycle = {
        # Never let a typo or accidental `tofu destroy` wipe a repo.
        prevent_destroy = true;
      };
    };

    # sourcehut_repository's import ID is just the repo name.
    import = [
      {
        for_each = "\${{ for k, v in local.repos : k => v if try(v.existing, true) }}";
        to = "sourcehut_repository.repos[each.key]";
        id = "\${each.key}";
      }
    ];

    moved = [
      {
        from = "module.repositories.sourcehut_repository.repos";
        to = "sourcehut_repository.repos";
      }
    ];

    output = {
      # sourcehut_repository exposes no URL attribute, so repo_urls is computed
      # by convention rather than read off the resource.
      repo_urls = {
        description = "Web URLs for all managed repositories, computed by convention (git.sr.ht/~owner/repo).";
        value = "\${{ for k, r in sourcehut_repository.repos : k => \"https://git.sr.ht/~${cfg.owner}/\${r.name}\" }}";
      };

      private_repos = {
        description = "Names of all private repositories.";
        value = "\${[for k, v in local.repos : k if v.visibility == \"private\"]}";
      };

      repo_count = {
        description = "Total number of managed repositories.";
        value = "\${length(local.repos)}";
      };
    };
  };
}
