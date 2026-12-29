{inputs, ...}: {
  imports = [inputs.git-hooks.flakeModule];

  perSystem = {
    pkgs,
    config,
    ...
  }: let
    unitConfigs = {
      DivitMittal = config.packages.divitmittal-config;
      DivitMittal-migration = config.packages.divitmittal-config-migration;
      DivitMittal-GitLab = config.packages.divitmittal-gitlab-config;
      DivitMittal-Codeberg = config.packages.divitmittal-codeberg-config;
      DivitMittal-Gitea = config.packages.divitmittal-gitea-config;
      DivitMittal-Sourcehut = config.packages.divitmittal-sourcehut-config;
    };
  in {
    ## Schema, compiled-config and secret-wiring invariants over every unit's config.tf.json.
    checks.org-data =
      pkgs.runCommand "forge-org-data" {
        nativeBuildInputs = [(pkgs.python3.withPackages (ps: [ps.pytest]))];
        FORGE_CONFIG_GITHUB = config.packages.divitmittal-config;
        FORGE_CONFIG_GITLAB = config.packages.divitmittal-gitlab-config;
        FORGE_CONFIG_CODEBERG = config.packages.divitmittal-codeberg-config;
        FORGE_CONFIG_GITEA = config.packages.divitmittal-gitea-config;
        FORGE_CONFIG_SOURCEHUT = config.packages.divitmittal-sourcehut-config;
      } ''
        ## A copy keeps pytest's rootdir out of /nix/store.
        cp ${../tests/test_org_data.py} test_org_data.py
        pytest -p no:cacheprovider -v test_org_data.py
        touch "$out"
      '';

    ## Plaintext-state migration, encrypted plans, key-provider guardrails and plaintext rejection.
    checks.github-state-encryption =
      pkgs.runCommand "github-state-encryption" {
        nativeBuildInputs = [pkgs.python3 config.packages.opentofu];
      } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        python3 ${../tests/check-state-encryption.py} \
          ${config.packages.divitmittal-config} \
          ${config.packages.divitmittal-config-migration} \
          ${../scripts}
        touch "$out"
      '';

    ## Offline provider & schema validation for every compiled unit using Nix-pinned providers.
    checks.tofu-validate =
      pkgs.runCommand "forge-tofu-validate" {
        nativeBuildInputs = [config.packages.opentofu];
      } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        ${pkgs.lib.concatStringsSep "\n" (
          pkgs.lib.mapAttrsToList (name: cfg: ''
            echo "==> Validating ${name}"
            unit_dir="$TMPDIR/validate/${name}"
            mkdir -p "$unit_dir"
            cp ${cfg} "$unit_dir/config.tf.json"
            tofu -chdir="$unit_dir" init -backend=false -input=false -no-color
            tofu -chdir="$unit_dir" validate -no-color
          '')
          unitConfigs
        )}
        touch "$out"
      '';

    pre-commit = {
      check.enable = true;

      settings = {
        enable = true;
        package = pkgs.prek;
        gitPackage = pkgs.gitFull;
        src = ../.;
        excludes = ["flake.lock"];
        default_stages = ["pre-commit"];
        hooks = {
          ## Formatting
          treefmt.enable = false;
          trim-trailing-whitespace.enable = true;
          mixed-line-endings.enable = false;

          check-added-large-files = {
            enable = true;
            excludes = [
              ## Images
              "\\.png"
              "\\.jpg"
              "\\.jpeg"
              "\\.svg"
              "\\.gif"
            ];
          };
          check-case-conflicts.enable = true;
          check-executables-have-shebangs.enable = true;
          check-shebang-scripts-are-executable.enable = true;

          fix-byte-order-marker.enable = true;
          check-merge-conflicts.enable = true;
          detect-private-keys.enable = true;

          ## Shell
          shellcheck.enable = true;
        };
      };
    };
  };
}
