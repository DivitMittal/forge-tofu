## Declarative provider declarations for forge-tofu units.
## Providers are pinned and supplied offline by Nix via `pkgs.opentofu.withPlugins`;
## credentials are read from each provider's native environment variables (never
## evaluated by Nix and never written into plaintext state).
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.providers;
in {
  options.forge.providers = {
    github = {
      enable = lib.mkEnableOption "integrations/github provider (reads GITHUB_TOKEN)";
      owner = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "GitHub user or organisation owner.";
      };
      version = lib.mkOption {
        type = lib.types.str;
        default = "~> 6.0";
        description = "Version constraint for integrations/github.";
      };
    };

    gitlab = {
      enable = lib.mkEnableOption "gitlabhq/gitlab provider (reads GITLAB_TOKEN)";
      baseUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional GitLab API base URL (defaults to https://gitlab.com/api/v4/).";
      };
      version = lib.mkOption {
        type = lib.types.str;
        # nixpkgs-2605 (x86_64-darwin) ships 18.11.0; nixpkgs-unstable ships 19.6.0.
        default = ">= 18.11, < 20.0";
        description = "Version constraint for gitlabhq/gitlab.";
      };
    };

    gitea = {
      enable = lib.mkEnableOption "go-gitea/gitea provider (reads GITEA_TOKEN)";
      baseUrl = lib.mkOption {
        type = lib.types.str;
        description = "Gitea instance base URL (e.g. https://codeberg.org or https://gitea.com).";
      };
      version = lib.mkOption {
        type = lib.types.str;
        # nixpkgs-2605 (x86_64-darwin) ships 0.7.0; nixpkgs-unstable ships 0.8.1.
        default = ">= 0.7, < 1.0";
        description = "Version constraint for go-gitea/gitea.";
      };
    };

    sourcehut = {
      enable = lib.mkEnableOption "wombelix/sourcehut provider (reads SRHT_TOKEN)";
      version = lib.mkOption {
        type = lib.types.str;
        default = "~> 1.0";
        description = "Version constraint for wombelix/sourcehut.";
      };
    };

    external = {
      enable = lib.mkEnableOption "hashicorp/external provider";
      version = lib.mkOption {
        type = lib.types.str;
        default = "~> 2.0";
        description = "Version constraint for hashicorp/external.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.github.enable {
      terraform.required_providers.github = {
        source = "integrations/github";
        inherit (cfg.github) version;
      };
      provider.github = lib.optionalAttrs (cfg.github.owner != null) {
        inherit (cfg.github) owner;
      };
    })

    (lib.mkIf cfg.gitlab.enable {
      terraform.required_providers.gitlab = {
        source = "gitlabhq/gitlab";
        inherit (cfg.gitlab) version;
      };
      provider.gitlab = lib.optionalAttrs (cfg.gitlab.baseUrl != null) {
        base_url = cfg.gitlab.baseUrl;
      };
    })

    (lib.mkIf cfg.gitea.enable {
      terraform.required_providers.gitea = {
        source = "go-gitea/gitea";
        inherit (cfg.gitea) version;
      };
      provider.gitea = {
        base_url = cfg.gitea.baseUrl;
      };
    })

    (lib.mkIf cfg.sourcehut.enable {
      terraform.required_providers.sourcehut = {
        source = "wombelix/sourcehut";
        inherit (cfg.sourcehut) version;
      };
      provider.sourcehut = {};
    })

    (lib.mkIf cfg.external.enable {
      terraform.required_providers.external = {
        source = "hashicorp/external";
        inherit (cfg.external) version;
      };
    })
  ];
}
