<h1 align='center'>forge-tofu</h1>

<div align='center'>
    <a href='https://opentofu.org/'><img src='https://img.shields.io/badge/OpenTofu-%3E%3D1.10-FFDA18?style=for-the-badge&logo=opentofu'/></a>
    <a href='https://terragrunt.gruntwork.io/'><img src='https://img.shields.io/badge/Terragrunt-run_--all-5C4EE5?style=for-the-badge'/></a>
    <a href='https://terranix.org/'><img src='https://img.shields.io/badge/Terranix-Nix_→_JSON-5277C3?style=for-the-badge&logo=nixos&logoColor=white'/></a>
    <a href='https://github.com/DivitMittal/forge-tofu/blob/main/LICENSE'><img src='https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=HONCL--1.0&logo=unlicense'/></a>
    <br>
    <a href="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-check.yml"><img src="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-check.yml/badge.svg" alt="nix flake check"/></a>
    <a href="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-lock-update.yml"><img src="https://github.com/DivitMittal/forge-tofu/actions/workflows/flake-lock-update.yml/badge.svg" alt="flake.lock update"/></a>
</div>

---

Repositories, branch protection and CI environments across five Git forges,
described as Nix data and reconciled by [OpenTofu](https://opentofu.org/). Qezta's repositories are
managed separately in [Qezta/infra](https://github.com/Qezta/infra).

## Architecture

```mermaid
flowchart LR
    subgraph data["Data"]
        nix["terranix/orgs/*.nix"]
    end
    subgraph unit["Terragrunt unit, one per forge"]
        json["locals.tf.json"]
        main["import blocks + modules"]
        state[("own state")]
    end
    age[("age files<br/>private repository")]
    forge{{"forge API"}}
    nix -- terranix --> json --> main
    age -- "decrypted at plan time" --> main
    main <--> state
    main --> forge
```

- **Nix holds data, HCL holds behaviour.** Repository maps are plain attribute sets compiled to JSON. Resources, lifecycle rules and imports stay in ordinary OpenTofu modules.
- **One unit per forge.** Each has its own provider, credentials and state, so an outage or a bad token affects one forge.
- **Generated files are not committed.** [Terragrunt](https://terragrunt.com/) writes the backend, provider, version and data files on each run.

| Unit | Provider | Scope |
| --- | --- | --- |
| GitHub | [`integrations/github`](https://github.com/integrations/terraform-provider-github) | Repositories, workflow permissions, Actions environments |
| GitLab | [`gitlabhq/gitlab`](https://gitlab.com/gitlab-org/terraform-provider-gitlab) | Repositories, branch protection |
| Codeberg, gitea.com (one unit each) | [`go-gitea/gitea`](https://gitea.com/gitea/terraform-provider-gitea) | Repositories, branch protection |
| SourceHut | [`wombelix/sourcehut`](https://registry.terraform.io/providers/wombelix/sourcehut/latest) | Repositories |

Only the GitHub unit is populated. The others are wired and validated, and
currently declare no repositories.

## Adoption and lifecycle

Most of these repositories existed before this project, so adoption is the
default path.

- **Imports are derived from the data.** An entry is imported unless it is marked as new, using `for_each` import blocks over the same map that defines the resources.
- **Renames keep identity.** The import reads the repository under its old name and the apply renames it in place.
- **Every repository resource sets `prevent_destroy`.** Removing an entry fails the plan instead of deleting a repository.
- **Archived GitHub repositories are a separate resource that ignores all changes.** GitHub accepts edits to them and silently drops them, which would otherwise show as permanent drift.
- **Forks are not managed.**

## Secrets

GitHub never returns the value of an Actions secret, so the live value cannot be
compared with the declared one. The design follows from that:

- A secret is declared against a **source key**, and the unit maps that key to an age file. The Nix data contains no values or paths.
- A secret with no source yet is declared as **pending**. It is reported as an output and never created or deleted.
- A missing age file stops the run. Placeholders exist for offline rendering, and a precondition prevents them from reaching GitHub.
- Secrets and variables that are not declared are left alone.

## State

Managing secrets puts their plaintext in state and in saved plans. The GitHub
unit therefore encrypts both with AES-GCM under a PBKDF2-derived key, and
enforces it, so OpenTofu refuses to read plaintext state. Migration from
plaintext is an explicit mode that permits the read and still encrypts every
write. The other units keep plain local state.

## Verification

- **Data tests** run on the compiled JSON: unknown keys, names that differ only by case, each forge's visibility values, and GitHub rename targets.
- **Cross-file tests** require the secret map in Nix and the source map in HCL to agree in both directions. A plan needs credentials to run, and would not report a source that is decrypted but unused.
- **The encryption test** runs OpenTofu on a fixture that uses the real encryption block. It migrates plaintext state, checks that the saved plan is encrypted, and confirms that plaintext is then rejected.
- **Provider validation** runs for every unit against its committed lock file. A small harness stands in for Terragrunt, whose inputs decrypt secrets when parsed.

## Limits

- State is local to one workstation, which suits a single operator.
- Losing the state passphrase makes the GitHub state unrecoverable. The repositories would have to be imported again.
- OpenTofu `check` blocks only warn. The rules that must hold are enforced by the data tests and preconditions.
- SourceHut has no branch protection to manage.

## References

- [Repository data](terranix/orgs)
- [Modules](modules)
- [License: HONCL-1.0](LICENSE)
