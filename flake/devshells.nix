{
  inputs,
  lib,
  ...
}: let
  customLib = import (inputs.infra-nixCfg + "/lib/custom.nix") {inherit (inputs.nixpkgs) lib;};
in {
  imports = [inputs.devshell.flakeModule];

  perSystem = {
    pkgs,
    config,
    ...
  }: let
    apm = customLib.mkApmBin pkgs;
  in {
    devshells.default = {
      devshell = rec {
        name = "forge-tofu";
        motd = "{202}Welcome to {91}${name} {202}devshell!{reset} \n $(menu)";
        startup = {
          git-hooks.text = ''
            ${config.pre-commit.installationScript}
          '';
          apm-init.text = customLib.mkApmInit pkgs apm;
          terranix-configs.text = ''
            _forge_root="''${PRJ_ROOT:-$PWD}"
            if [ "''${FORGE_TOFU_ALLOW_PLAINTEXT_STATE_MIGRATION:-false}" = "true" ]; then
              _github_cfg="${config.packages.divitmittal-config-migration}"
            else
              _github_cfg="${config.packages.divitmittal-config}"
            fi

            mkdir -p \
              "$_forge_root/orgs/DivitMittal" \
              "$_forge_root/orgs/DivitMittal-GitLab" \
              "$_forge_root/orgs/DivitMittal-Codeberg" \
              "$_forge_root/orgs/DivitMittal-Gitea" \
              "$_forge_root/orgs/DivitMittal-Sourcehut"

            ln -sfn "$_github_cfg" "$_forge_root/orgs/DivitMittal/config.tf.json"
            ln -sfn "${config.packages.divitmittal-gitlab-config}" "$_forge_root/orgs/DivitMittal-GitLab/config.tf.json"
            ln -sfn "${config.packages.divitmittal-codeberg-config}" "$_forge_root/orgs/DivitMittal-Codeberg/config.tf.json"
            ln -sfn "${config.packages.divitmittal-gitea-config}" "$_forge_root/orgs/DivitMittal-Gitea/config.tf.json"
            ln -sfn "${config.packages.divitmittal-sourcehut-config}" "$_forge_root/orgs/DivitMittal-Sourcehut/config.tf.json"
            unset _forge_root _github_cfg
          '';
          github-token.text = ''
            if [ -z "''${GITHUB_TOKEN:-}" ]; then
              if [ -n "''${GITHUB_TOKEN_DIVITMITTAL:-}" ]; then
                export GITHUB_TOKEN="$GITHUB_TOKEN_DIVITMITTAL"
              elif command -v gh >/dev/null 2>&1; then
                _gh_token="$(gh auth token 2>/dev/null || true)"
                if [ -n "$_gh_token" ]; then
                  export GITHUB_TOKEN="$_gh_token"
                fi
                unset _gh_token
              fi
            fi
          '';
        };
        packages =
          lib.attrsets.attrValues {
            inherit
              (pkgs)
              ### LSPs & Formatters
              ## Nix
              nixd
              alejandra
              ## CLI tools
              python3
              terraform-mcp-server
              ## Forge CLIs, one per provider, for manual API calls,
              ## verification and token minting
              gh # GitHub
              glab # GitLab
              tea # Gitea instances (Codeberg, gitea.com)
              hut # SourceHut
              ;
            ## OpenTofu with all Nix-pinned forge providers + multi-unit runner
            inherit (config.packages) opentofu forge-tofu;
            ## AI context
            inherit apm;
          }
          ++ [inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default];
      };
    };
  };
}
