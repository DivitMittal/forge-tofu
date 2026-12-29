<h1 align='center'>forge-tofu</h1>

<div align='center'>
    <a href='https://opentofu.org/'><img src='https://img.shields.io/badge/OpenTofu-%3E%3D1.10-FFDA18?style=for-the-badge&logo=opentofu'/></a>
    <a href='https://terranix.org/'><img src='https://img.shields.io/badge/Terranix-Nix_→_JSON-5277C3?style=for-the-badge&logo=nixos&logoColor=white'/></a>
    <a href='https://github.com/DivitMittal/forge-tofu/blob/main/LICENSE'><img src='https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=HONCL--1.0&logo=unlicense'/></a>
    <br>
    <a href="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-check.yml"><img src="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-check.yml/badge.svg" alt="nix flake check"/></a>
    <a href="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-lock-update.yml"><img src="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-lock-update.yml/badge.svg" alt="flake.lock update"/></a>
</div>

---

Repositories, branch protection and CI environments across five Git forges,
described in Nix ([Terranix](https://terranix.org/)) and reconciled directly by
[OpenTofu](https://opentofu.org/).

## Architecture

```mermaid
flowchart LR
    subgraph nix["Nix (Terranix)"]
        lib["terranix/lib/**"]
        mods["terranix/modules/**"]
        orgs["terranix/orgs/*.nix"]
    end
    subgraph unit["Unit directory: orgs/<Unit>"]
        json["config.tf.json<br/>(devshell symlink)"]
        state[("terraform.tfstate")]
    end
    age[("age files<br/>private repository")]
    tofu["tofu -chdir=orgs/<Unit>"]
    forge{{"forge API"}}
    lib --> json
    mods --> json
    orgs --> json
    json --> tofu
    age -- "decrypted at plan time" --> tofu
    tofu <--> state
    tofu --> forge
```

- **Nix compiles the entire OpenTofu configuration.** There is no hand-written HCL and no Terragrunt. Shared library modules (`terranix/lib`), forge modules (`terranix/modules`) and per-unit data (`terranix/orgs`) compile to a single `config.tf.json` per unit.
- **One unit per forge.** Each has its own provider, credentials and state, so an outage or a bad token affects one forge.
- **Generated files and providers are managed by Nix.** Entering the devshell symlinks each unit's compiled `config.tf.json` into `orgs/<Unit>/` and supplies `opentofu` bundled with all Nix-pinned forge providers (`opentofu.withPlugins`).

| Unit | Directory | Provider | Scope |
| --- | --- | --- | --- |
| GitHub | `orgs/DivitMittal` | [`integrations/github`](https://github.com/integrations/terraform-provider-github) | Repositories, workflow permissions, Actions environments |
| GitLab | `orgs/DivitMittal-GitLab` | [`gitlabhq/gitlab`](https://gitlab.com/gitlab-org/terraform-provider-gitlab) | Repositories, branch protection |
| Codeberg | `orgs/DivitMittal-Codeberg` | [`go-gitea/gitea`](https://gitea.com/gitea/terraform-provider-gitea) | Repositories, branch protection |
| gitea.com | `orgs/DivitMittal-Gitea` | [`go-gitea/gitea`](https://gitea.com/gitea/terraform-provider-gitea) | Repositories, branch protection |
| SourceHut | `orgs/DivitMittal-Sourcehut` | [`wombelix/sourcehut`](https://registry.terraform.io/providers/wombelix/sourcehut/latest) | Repositories |

Only the GitHub unit is populated. The others are wired and validated, and
currently declare no repositories.

## Usage

Enter the devshell (or run `direnv allow`) to symlink every unit's `config.tf.json`,
install the Nix-pinned `tofu` binary, and populate `GITHUB_TOKEN` from
`GITHUB_TOKEN_DIVITMITTAL` or `gh auth token`:

```sh
nix develop
tofu -chdir=orgs/DivitMittal init
tofu -chdir=orgs/DivitMittal plan
```

For non-GitHub units, wrap the command with `scripts/with-forge-token` to decrypt
the unit's age token into its native provider environment variable (`GITLAB_TOKEN`,
`GITEA_TOKEN`, `SRHT_TOKEN`):

```sh
./scripts/with-forge-token DivitMittal-GitLab tofu -chdir=orgs/DivitMittal-GitLab plan
```

For multi-unit runs across all (or selected) forges — refreshing each unit's
`config.tf.json` symlink and injecting tokens automatically — use the `forge-tofu`
flake app (also on `PATH` inside the devshell):

```sh
nix run . -- validate
nix run . -- plan
nix run . -- -u github -u gitlab plan
nix run . -- -k plan          # continue across remaining units on error
```

To inspect a unit's compiled JSON directly:

```sh
nix build .#divitmittal-config --print-out-paths | xargs cat | jq
```

## Adoption and lifecycle

Most of these repositories existed before this project, so adoption is the
default path.

- **Imports are derived from the data.** An entry is imported unless it is marked as new, using `for_each` import blocks over the same map that defines the resources.
- **Renames keep identity.** The import reads the repository under its old name and the apply renames it in place.
- **Every repository resource sets `prevent_destroy`.** Removing an entry fails the plan instead of deleting a repository.
- **Archived GitHub repositories are a separate resource that ignores all changes.** GitHub accepts edits to them and silently drops them, which would otherwise show as permanent drift.
- **Forks are not managed.**

## Secrets

No secret values are ever evaluated by Nix or written into `config.tf.json`.

- **Provider tokens** are read from each provider's native environment variable (`GITHUB_TOKEN`, `GITLAB_TOKEN`, `GITEA_TOKEN`, `SRHT_TOKEN`). The devshell populates `GITHUB_TOKEN` automatically; `scripts/with-forge-token` decrypts the others from age on demand.
- **GitHub Actions secrets** are never returned by the GitHub API, so live values cannot be compared with declared ones:
  - A secret is declared against a **source key**, and `locals.actions_secret_sources` maps that key to an age file path. Decryption happens at plan/apply time via OpenTofu `data "external"` (`scripts/tofu-external-secret` → `scripts/read-actions-secret`).
  - A secret with no source yet is declared as **pending**. It is reported as an output and never created or deleted.
  - A missing age file stops the run. Placeholders exist for offline rendering (`FORGE_TOFU_PLACEHOLDER_SECRETS=1`), and a precondition prevents them from reaching GitHub.
  - Secrets and variables that are not declared are left alone.

## State

Managing secrets puts their plaintext in state and in saved plans. The GitHub
unit therefore encrypts both with AES-GCM under a PBKDF2-derived key chained to
OpenTofu's `key_provider "external"` (`scripts/tofu-key-provider` →
`scripts/read-actions-secret`, overrideable via `FORGE_TOFU_STATE_PASSPHRASE`),
and enforces it so OpenTofu refuses to read plaintext state.

Migration from plaintext is an explicit config variant: entering the devshell
with `FORGE_TOFU_ALLOW_PLAINTEXT_STATE_MIGRATION=true` symlinks
`divitmittal-config-migration`, which permits reading plaintext once while
encrypting every write. The other units keep plain local state at
`orgs/<Unit>/terraform.tfstate`.

## Verification

All checks run offline inside the Nix sandbox via `nix flake check`:

- **Data and config tests** (`checks.org-data`) run over each unit's compiled `config.tf.json`: unknown keys, names that differ only by case, each forge's visibility values, GitHub topic/rename/archived rules, provider/backend/encryption/`prevent_destroy` invariants, and bidirectional agreement between declared Actions secrets and `locals.actions_secret_sources`.
- **State encryption test** (`checks.github-state-encryption`) exercises the compiled `terraform.encryption` blocks (default and migration) with `scripts/tofu-key-provider`: migrates plaintext state, checks that saved plans are encrypted, verifies key-provider guardrails, and confirms plaintext is then rejected.
- **Offline provider validation** (`checks.tofu-validate`) runs `tofu init -backend=false && tofu validate` for every unit (plus the migration variant) using the Nix-pinned `opentofu.withPlugins` with no registry downloads.

## Limits

- State is local to one workstation, which suits a single operator.
- Losing the state passphrase makes the GitHub state unrecoverable. The repositories would have to be imported again.
- OpenTofu `check` blocks only warn. The rules that must hold are enforced by Nix assertions, data tests and preconditions.
- SourceHut has no branch protection to manage.

## References

- [Repository data](terranix/orgs)
- [Forge modules](terranix/modules)
- [Shared library](terranix/lib)
- [License: HONCL-1.0](LICENSE)
