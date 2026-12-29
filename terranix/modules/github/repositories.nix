## GitHub repositories and Actions workflow permissions (flattened from modules/repositories).
{
  config,
  lib,
  ...
}: let
  repos = config.locals.repos or {};
  activeReposMissingDescription = lib.attrNames (
    lib.filterAttrs (
      _: v:
        !(v.archived or false)
        && ((v.description or null) == null || (v.description or "") == "")
    )
    repos
  );
  invalidWorkflowPerms = lib.attrNames (
    lib.filterAttrs (
      _: v:
        !(builtins.elem (v.workflow_permissions or "read") ["read" "write"])
    )
    repos
  );
in {
  assertions = [
    {
      assertion = activeReposMissingDescription == [];
      message = "All active GitHub repositories must have a non-empty description: ${lib.concatStringsSep ", " activeReposMissingDescription}";
    }
    {
      assertion = invalidWorkflowPerms == [];
      message = "workflow_permissions must be \"read\" or \"write\": ${lib.concatStringsSep ", " invalidWorkflowPerms}";
    }
  ];

  locals = {
    repos = lib.mkDefault {};
    active_repos = "\${{ for k, v in local.repos : k => v if !try(v.archived, false) }}";
    archived_repos = "\${{ for k, v in local.repos : k => v if try(v.archived, false) }}";
  };

  resource = {
    github_repository = {
      repos = {
        for_each = "\${local.active_repos}";

        name = "\${each.key}";
        description = "\${each.value.description}";
        visibility = "\${each.value.visibility}";

        has_issues = "\${try(each.value.has_issues, true)}";
        has_wiki = false;
        has_projects = false;
        archived = "\${try(each.value.archived, false)}";

        delete_branch_on_merge = "\${each.value.delete_branch_on_merge}";
        topics = "\${each.value.topics}";
        homepage_url = "\${try(each.value.homepage_url, null)}";

        vulnerability_alerts = true;

        lifecycle = {
          prevent_destroy = true;
          ignore_changes = ["auto_init"];
        };
      };

      archived = {
        for_each = "\${local.archived_repos}";

        name = "\${each.key}";
        description = "\${each.value.description}";
        visibility = "\${each.value.visibility}";
        archived = true;

        lifecycle = {
          prevent_destroy = true;
          ignore_changes = "all";
        };
      };
    };

    github_workflow_repository_permissions.repos = {
      for_each = "\${local.active_repos}";

      repository = "\${github_repository.repos[each.key].name}";
      default_workflow_permissions = "\${try(each.value.workflow_permissions, \"read\")}";
      can_approve_pull_request_reviews = "\${try(each.value.actions_can_create_prs, true)}";
    };
  };

  import = [
    {
      for_each = "\${{ for k, v in local.repos : k => v if try(v.existing, true) && !try(v.archived, false) }}";
      to = "github_repository.repos[each.key]";
      id = "\${try(each.value.renamed_from, each.key)}";
    }
    {
      for_each = "\${{ for k, v in local.repos : k => v if try(v.existing, true) && try(v.archived, false) }}";
      to = "github_repository.archived[each.key]";
      id = "\${each.key}";
    }
  ];

  moved = [
    {
      from = "module.repositories.github_repository.repos";
      to = "github_repository.repos";
    }
    {
      from = "module.repositories.github_repository.archived";
      to = "github_repository.archived";
    }
    {
      from = "module.repositories.github_workflow_repository_permissions.repos";
      to = "github_workflow_repository_permissions.repos";
    }
  ];

  output = {
    repo_urls = {
      description = "HTML URLs for all managed repositories.";
      value = "\${{ for k, r in merge(github_repository.repos, github_repository.archived) : k => r.html_url }}";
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

    write_workflow_repos = {
      description = "Repos whose GITHUB_TOKEN defaults to write access (should stay short).";
      value = "\${[for k, r in github_workflow_repository_permissions.repos : k if r.default_workflow_permissions == \"write\"]}";
    };
  };
}
