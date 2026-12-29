## GitHub Actions environments, secrets and variables (flattened from modules/actions-environments).
## Secret values are decrypted at plan/apply time via `data.external.actions_secret`
## calling `scripts/tofu-external-secret` -> `scripts/read-actions-secret` (never evaluated by Nix).
{
  config,
  lib,
  ...
}: let
  actionsEnvs = config.locals.actions_environments or {};
  secretSources = config.locals.actions_secret_sources or {};

  activeSourceKeys = lib.unique (
    lib.concatLists (
      lib.mapAttrsToList (
        _: envs:
          lib.concatLists (
            lib.mapAttrsToList (_: envCfg: builtins.attrValues (envCfg.secrets or {})) envs
          )
      )
      actionsEnvs
    )
  );

  missingSourceKeys = builtins.filter (k: !(builtins.hasAttr k secretSources)) activeSourceKeys;
  unusedSourceKeys = builtins.filter (k: !(builtins.elem k activeSourceKeys)) (builtins.attrNames secretSources);
in {
  forge.providers.external.enable = true;

  assertions = [
    {
      assertion = missingSourceKeys == [];
      message = "Missing GitHub Actions secret sources in locals.actions_secret_sources: ${lib.concatStringsSep ", " missingSourceKeys}";
    }
    {
      assertion = unusedSourceKeys == [];
      message = "Unused GitHub Actions secret sources in locals.actions_secret_sources: ${lib.concatStringsSep ", " unusedSourceKeys}";
    }
  ];

  locals = {
    actions_environments = lib.mkDefault {};
    actions_secret_sources = lib.mkDefault {};

    environments = "\${merge(concat([{}], [for repo, environments in try(local.actions_environments, {}) : { for environment, config in environments : \"\${repo}:\${environment}\" => merge(config, { repository = repo, environment = environment }) }])...)}";

    environment_secrets = "\${merge(concat([{}], [for environment_key, environment in local.environments : { for secret_name, source_key in try(environment.secrets, {}) : \"\${environment_key}:\${secret_name}\" => { repository = environment.repository, environment = environment.environment, secret_name = secret_name, source_key = source_key } }])...)}";

    environment_variables = "\${merge(concat([{}], [for environment_key, environment in local.environments : { for variable_name, value in try(environment.variables, {}) : \"\${environment_key}:\${variable_name}\" => { repository = environment.repository, environment = environment.environment, variable_name = variable_name, value = value } }])...)}";

    actions_environment_import_ids = "\${merge(concat([{}], [for repo, environments in try(local.actions_environments, {}) : { for environment, config in environments : \"\${repo}:\${environment}\" => \"\${repo}:\${environment}\" if try(config.existing, true) }])...)}";

    actions_environment_variable_import_ids = "\${merge(concat([{}], flatten([for repo, environments in try(local.actions_environments, {}) : [for environment, config in environments : { for name in try(config.existing_variables, []) : \"\${repo}:\${environment}:\${name}\" => \"\${repo}:\${environment}:\${name}\" if contains(keys(try(config.variables, {})), name) }]]))...)}";

    github_actions_secret_values = "\${{ for k, d in data.external.actions_secret : k => sensitive(d.result[\"value\"]) }}";
  };

  data.external.actions_secret = {
    for_each = "\${local.actions_secret_sources}";
    program = ["../../scripts/tofu-external-secret"];
    query = {
      source_key = "\${each.key}";
      secret_path = "\${each.value}";
    };
  };

  resource = {
    github_repository_environment.environments = {
      for_each = "\${local.environments}";

      repository = "\${each.value.repository}";
      environment = "\${each.value.environment}";

      can_admins_bypass = "\${try(each.value.can_admins_bypass, true)}";
      prevent_self_review = "\${try(each.value.prevent_self_review, false)}";
      wait_timer = "\${try(each.value.wait_timer, null)}";

      dynamic.deployment_branch_policy = {
        for_each = "\${try(each.value.deployment_branch_policy, null) == null ? [] : [each.value.deployment_branch_policy]}";
        content = {
          protected_branches = "\${deployment_branch_policy.value.protected_branches}";
          custom_branch_policies = "\${deployment_branch_policy.value.custom_branch_policies}";
        };
      };

      depends_on = ["github_repository.repos"];
    };

    github_actions_environment_secret.secrets = {
      for_each = "\${local.environment_secrets}";

      repository = "\${each.value.repository}";
      environment = "\${github_repository_environment.environments[\"\${each.value.repository}:\${each.value.environment}\"].environment}";
      secret_name = "\${each.value.secret_name}";
      plaintext_value = "\${local.github_actions_secret_values[each.value.source_key]}";

      lifecycle = {
        precondition = [
          {
            condition = "\${!startswith(nonsensitive(local.github_actions_secret_values[each.value.source_key]), \"PLACEHOLDER__MISSING_SECRET__\")}";
            error_message = "Refusing to manage GitHub Actions secret \${each.value.secret_name} with placeholder source \${each.value.source_key}. Decrypt the real value before planning or applying.";
          }
        ];
      };
    };

    github_actions_environment_variable.variables = {
      for_each = "\${local.environment_variables}";

      repository = "\${each.value.repository}";
      environment = "\${github_repository_environment.environments[\"\${each.value.repository}:\${each.value.environment}\"].environment}";
      variable_name = "\${each.value.variable_name}";
      value = "\${each.value.value}";
    };
  };

  import = [
    {
      for_each = "\${local.actions_environment_import_ids}";
      to = "github_repository_environment.environments[each.key]";
      id = "\${each.value}";
    }
    {
      for_each = "\${local.actions_environment_variable_import_ids}";
      to = "github_actions_environment_variable.variables[each.key]";
      id = "\${each.value}";
    }
  ];

  moved = [
    {
      from = "module.actions_environments.github_repository_environment.environments";
      to = "github_repository_environment.environments";
    }
    {
      from = "module.actions_environments.github_actions_environment_secret.secrets";
      to = "github_actions_environment_secret.secrets";
    }
    {
      from = "module.actions_environments.github_actions_environment_variable.variables";
      to = "github_actions_environment_variable.variables";
    }
  ];

  output.actions_environments_pending = {
    description = "Actions secrets/variables declared but awaiting an age file or value.";
    value = "\${{ for key, environment in local.environments : key => { secrets = sort(keys(try(environment.pending_secrets, {}))), variables = sort(try(environment.pending_variables, [])) } if length(try(environment.pending_secrets, {})) + length(try(environment.pending_variables, [])) > 0 }}";
  };
}
