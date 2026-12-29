## Gitea / Codeberg repositories (flattened from modules/repositories-gitea).
##
## The go-gitea/gitea provider has no `topics` attribute on gitea_repository
## (unlike GitHub/GitLab), so `topics` entries in the shared repo schema are
## ignored here.
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.gitea;
  repos = config.locals.repos or {};
  activeReposMissingDescription = lib.attrNames (
    lib.filterAttrs (
      _: v:
        !(v.archived or false)
        && ((v.description or null) == null || (v.description or "") == "")
    )
    repos
  );
in {
  options.forge.gitea = {
    owner = lib.mkOption {
      type = lib.types.str;
      description = "Gitea/Codeberg username or organisation name that owns these repositories.";
    };
  };

  config = {
    assertions = [
      {
        assertion = activeReposMissingDescription == [];
        message = "All active Gitea repositories must have a non-empty description: ${lib.concatStringsSep ", " activeReposMissingDescription}";
      }
    ];

    locals.repos = lib.mkDefault {};

    resource.gitea_repository.repos = {
      for_each = "\${local.repos}";

      username = cfg.owner;
      name = "\${each.key}";
      description = "\${each.value.description}";
      private = "\${each.value.visibility == \"private\"}";

      has_issues = "\${try(each.value.has_issues, true)}";
      has_wiki = false; # wikis unused across all personal repos
      has_projects = false; # native project management unused
      archived = "\${try(each.value.archived, false)}";

      website = "\${try(each.value.homepage_url, null)}";

      lifecycle = {
        # Never let a typo or accidental `tofu destroy` wipe a repo.
        prevent_destroy = true;
      };
    };

    # gitea_repository's import ID is "<owner>/<repo>", not just the repo name.
    import = [
      {
        for_each = "\${{ for k, v in local.repos : k => v if try(v.existing, true) }}";
        to = "gitea_repository.repos[each.key]";
        id = "${cfg.owner}/\${each.key}";
      }
    ];

    moved = [
      {
        from = "module.repositories.gitea_repository.repos";
        to = "gitea_repository.repos";
      }
    ];

    output = {
      repo_urls = {
        description = "HTML URLs for all managed repositories.";
        value = "\${{ for k, r in gitea_repository.repos : k => r.html_url }}";
      };

      private_repos = {
        description = "Names of all private repositories.";
        value = "\${[for k, v in local.repos : k if v.visibility == \"private\"]}";
      };

      archived_repos = {
        description = "Names of all archived repositories.";
        value = "\${[for k, v in local.repos : k if try(v.archived, false)]}";
      };

      repo_count = {
        description = "Total number of managed repositories.";
        value = "\${length(local.repos)}";
      };
    };
  };
}
