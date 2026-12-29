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

    divitmittal-config = mkUnitConfig [../terranix/orgs/DivitMittal.nix];
    divitmittal-config-migration = mkUnitConfig [
      ../terranix/orgs/DivitMittal.nix
      {forge.encryption.allowPlaintextStateMigration = true;}
    ];
    divitmittal-gitlab-config = mkUnitConfig [../terranix/orgs/DivitMittal-GitLab.nix];
    divitmittal-codeberg-config = mkUnitConfig [../terranix/orgs/DivitMittal-Codeberg.nix];
    divitmittal-gitea-config = mkUnitConfig [../terranix/orgs/DivitMittal-Gitea.nix];
    divitmittal-sourcehut-config = mkUnitConfig [../terranix/orgs/DivitMittal-Sourcehut.nix];

    forge-tofu = pkgs.writeShellApplication {
      name = "forge-tofu";
      runtimeInputs = [
        opentofu
        pkgs.git
        pkgs.gh
        pkgs.python3
        inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
      text = ''
        all_units=(
          DivitMittal
          DivitMittal-GitLab
          DivitMittal-Codeberg
          DivitMittal-Gitea
          DivitMittal-Sourcehut
        )

        usage() {
          cat <<'EOF'
        Usage: forge-tofu [OPTIONS] [--] <tofu-subcommand> [tofu-args...]

        Run OpenTofu across all (or selected) forge-tofu units, refreshing each
        unit's config.tf.json symlink and injecting forge tokens automatically.

        Options:
          -u, --unit <name>   Target a specific unit (repeatable). Accepts full names
                              (DivitMittal, DivitMittal-GitLab, ...) or short aliases
                              (github, gitlab, codeberg, gitea, sourcehut).
          -k, --keep-going    Continue running remaining units if one fails.
              --no-token      Skip scripts/with-forge-token token injection.
              --list          List available units and exit.
          -h, --help          Show this help message.

        Examples:
          nix run . -- validate
          nix run . -- plan
          nix run . -- -u github -u gitlab plan
          nix run . -- -k plan
        EOF
        }

        resolve_unit() {
          case "$1" in
            DivitMittal | github) printf '%s\n' DivitMittal ;;
            DivitMittal-GitLab | gitlab) printf '%s\n' DivitMittal-GitLab ;;
            DivitMittal-Codeberg | codeberg) printf '%s\n' DivitMittal-Codeberg ;;
            DivitMittal-Gitea | gitea) printf '%s\n' DivitMittal-Gitea ;;
            DivitMittal-Sourcehut | sourcehut) printf '%s\n' DivitMittal-Sourcehut ;;
            *)
              printf 'error: unknown unit: %s\n' "$1" >&2
              printf 'available units: %s\n' "''${all_units[*]}" >&2
              exit 64
              ;;
          esac
        }

        unit_config() {
          case "$1" in
            DivitMittal)
              if [ "''${FORGE_TOFU_ALLOW_PLAINTEXT_STATE_MIGRATION:-false}" = "true" ]; then
                printf '%s\n' "${divitmittal-config-migration}"
              else
                printf '%s\n' "${divitmittal-config}"
              fi
              ;;
            DivitMittal-GitLab) printf '%s\n' "${divitmittal-gitlab-config}" ;;
            DivitMittal-Codeberg) printf '%s\n' "${divitmittal-codeberg-config}" ;;
            DivitMittal-Gitea) printf '%s\n' "${divitmittal-gitea-config}" ;;
            DivitMittal-Sourcehut) printf '%s\n' "${divitmittal-sourcehut-config}" ;;
          esac
        }

        needs_token() {
          case "''${1:-}" in
            validate | init | version | providers | graph | fmt | -version | --version | -help | --help)
              return 1
              ;;
            *)
              return 0
              ;;
          esac
        }

        selected_units=()
        keep_going=false
        no_token=false

        while [ "$#" -gt 0 ]; do
          case "$1" in
            -u | --unit)
              if [ "$#" -lt 2 ]; then
                printf 'error: %s requires a unit name\n' "$1" >&2
                exit 64
              fi
              selected_units+=("$(resolve_unit "$2")")
              shift 2
              ;;
            -k | --keep-going)
              keep_going=true
              shift
              ;;
            --no-token)
              no_token=true
              shift
              ;;
            --list)
              printf '%s\n' "''${all_units[@]}"
              exit 0
              ;;
            -h | --help)
              usage
              exit 0
              ;;
            --)
              shift
              break
              ;;
            -*)
              printf 'error: unknown option: %s (use -- before tofu flags)\n' "$1" >&2
              exit 64
              ;;
            *)
              break
              ;;
          esac
        done

        if [ "$#" -eq 0 ]; then
          usage >&2
          exit 64
        fi

        if [ "''${#selected_units[@]}" -eq 0 ]; then
          selected_units=("''${all_units[@]}")
        fi

        repo_root="$(git rev-parse --show-toplevel 2>/dev/null || printf '%s' "''${PRJ_ROOT:-$PWD}")"
        subcmd="$1"
        failed=()

        for unit in "''${selected_units[@]}"; do
          unit_dir="$repo_root/orgs/$unit"
          mkdir -p "$unit_dir"
          ln -sfn "$(unit_config "$unit")" "$unit_dir/config.tf.json"

          printf '\n==> %s\n' "$unit"

          rc=0
          if [ "$subcmd" != "init" ] && [ "$subcmd" != "version" ] && [ ! -d "$unit_dir/.terraform" ]; then
            tofu -chdir="$unit_dir" init -input=false || rc=$?
          fi

          if [ "$rc" -eq 0 ]; then
            if [ "$no_token" = "false" ] && needs_token "$subcmd"; then
              "$repo_root/scripts/with-forge-token" "$unit" tofu -chdir="$unit_dir" "$@" || rc=$?
            else
              tofu -chdir="$unit_dir" "$@" || rc=$?
            fi
          fi

          if [ "$rc" -ne 0 ]; then
            if [ "$keep_going" = "true" ]; then
              failed+=("$unit (exit $rc)")
            else
              exit "$rc"
            fi
          fi
        done

        if [ "''${#failed[@]}" -gt 0 ]; then
          printf '\nfailed units:\n' >&2
          printf '  - %s\n' "''${failed[@]}" >&2
          exit 1
        fi
      '';
    };
  in {
    packages = {
      inherit
        opentofu
        forge-tofu
        divitmittal-config
        divitmittal-config-migration
        divitmittal-gitlab-config
        divitmittal-codeberg-config
        divitmittal-gitea-config
        divitmittal-sourcehut-config
        ;
      default = forge-tofu;
    };

    apps = let
      forgeApp = {
        type = "app";
        program = "${forge-tofu}/bin/forge-tofu";
        meta.description = "Run OpenTofu across all or selected forge-tofu units";
      };
    in {
      forge-tofu = forgeApp;
      default = forgeApp;
    };
  };
}
