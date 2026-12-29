## GitLab projects (flattened from modules/repositories-gitlab).
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.gitlab;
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
  options.forge.gitlab = {
    namespaceId = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "GitLab group namespace ID that owns these projects. Leave null to create projects under the authenticated user's personal namespace.";
    };
  };

  config = {
    assertions = [
      {
        assertion = activeReposMissingDescription == [];
        message = "All active GitLab repositories must have a non-empty description: ${lib.concatStringsSep ", " activeReposMissingDescription}";
      }
    ];

    locals.repos = lib.mkDefault {};

    resource.gitlab_project.repos =
      {
        for_each = "\${local.repos}";

        name = "\${each.key}";
        description = "\${each.value.description}";

        visibility_level = "\${each.value.visibility}";

        issues_access_level = "\${try(each.value.has_issues, true) ? \"enabled\" : \"disabled\"}";
        wiki_access_level = "disabled"; # wikis unused across all personal repos
        archived = "\${try(each.value.archived, false)}";

        # Delete merged MR branches automatically — good hygiene for active repos.
        remove_source_branch_after_merge = "\${each.value.delete_branch_on_merge}";

        topics = "\${try(each.value.topics, [])}";

        lifecycle = {
          # Never let a typo or accidental `tofu destroy` wipe a repo.
          prevent_destroy = true;
        };
      }
      // lib.optionalAttrs (cfg.namespaceId != null) {
        namespace_id = cfg.namespaceId;
      };

    # The GitLab provider's import ID is the numeric project ID or its full
    # "namespace/path" — not just the project name like GitHub's provider. Once
    # `locals.repos` is populated with real projects, adjust `id` if needed
    # before running `tofu plan`.
    import = [
      {
        for_each = "\${{ for k, v in local.repos : k => v if try(v.existing, true) }}";
        to = "gitlab_project.repos[each.key]";
        id = "\${each.key}";
      }
    ];

    moved = [
      {
        from = "module.repositories.gitlab_project.repos";
        to = "gitlab_project.repos";
      }
    ];

    output = {
      repo_urls = {
        description = "Web URLs for all managed projects.";
        value = "\${{ for k, r in gitlab_project.repos : k => r.web_url }}";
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
