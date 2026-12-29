## Expose Nix-pinned OpenTofu (with all forge providers) and terranix-compiled
## `config.tf.json` derivations per org unit.
##
## Build manually for inspection:
##   nix build .#divitmittal-config --print-out-paths | xargs cat | jq
##   nix build .#divitmittal-gitea-config --print-out-paths | xargs cat | jq
{inputs, ...}: {
  # Pass the perSystem pkgs (nixpkgs-26.05-darwin on x86_64-darwin) rather than
  # `system`, which would make terranix import its own nixpkgs input.
  perSystem = {pkgs, ...}: let
    sourcehutProvider = pkgs.terraform-providers.mkProvider {
      owner = "wombelix";
      repo = "terraform-provider-sourcehut";
      rev = "v1.0.1";
      version = "1.0.1";
      hash = "sha256-XxSWy9rn+rdkWbBmJh9CsfMWs9hx/4Od3BjmojLMY5k=";
      vendorHash = "sha256-hBGDq/0mmPHwIgWpDX6bHrYtSCGKZcyVR0Uth7+xI6Q=";
      homepage = "https://registry.terraform.io/providers/wombelix/sourcehut";
      spdx = "MPL-2.0";
    };

    opentofu = pkgs.opentofu.withPlugins (p: [
      p.integrations_github
      p.gitlabhq_gitlab
      p.go-gitea_gitea
      p.hashicorp_external
      sourcehutProvider
    ]);

    mkUnitConfig = modules:
      inputs.terranix.lib.terranixConfiguration {
        inherit pkgs modules;
      };
  in {
    packages = {
      inherit opentofu;

      divitmittal-config = mkUnitConfig [../terranix/orgs/DivitMittal.nix];
      divitmittal-config-migration = mkUnitConfig [
        ../terranix/orgs/DivitMittal.nix
        {forge.encryption.allowPlaintextStateMigration = true;}
      ];

      divitmittal-gitlab-config = mkUnitConfig [../terranix/orgs/DivitMittal-GitLab.nix];
      divitmittal-codeberg-config = mkUnitConfig [../terranix/orgs/DivitMittal-Codeberg.nix];
      divitmittal-gitea-config = mkUnitConfig [../terranix/orgs/DivitMittal-Gitea.nix];
      divitmittal-sourcehut-config = mkUnitConfig [../terranix/orgs/DivitMittal-Sourcehut.nix];
    };
  };
}
