"""Schema, compiled-config, and secret-wiring invariants for terranix org units.

Every unit compiles from `terranix/orgs/<Unit>.nix` (plus `terranix/lib/**` and
`terranix/modules/**`) to a complete `config.tf.json`. These tests run offline
in the Nix sandbox over every unit's compiled JSON, checking repo data schema,
GitHub-specific rules, Actions secret-source agreement, and structural
invariants on the generated OpenTofu configuration (providers, backend,
encryption, and prevent_destroy).

Paths come from the flake check: FORGE_CONFIG_<ORG> per org.
"""
import json
import os
import re

import pytest

ORGS = {
    "github": ("FORGE_CONFIG_GITHUB", {"public", "private"}, "integrations/github", "github_repository"),
    "gitlab": ("FORGE_CONFIG_GITLAB", {"public", "private", "internal"}, "gitlabhq/gitlab", "gitlab_project"),
    "codeberg": ("FORGE_CONFIG_CODEBERG", {"public", "private"}, "go-gitea/gitea", "gitea_repository"),
    "gitea": ("FORGE_CONFIG_GITEA", {"public", "private"}, "go-gitea/gitea", "gitea_repository"),
    "sourcehut": ("FORGE_CONFIG_SOURCEHUT", {"public", "private", "unlisted"}, "wombelix/sourcehut", "sourcehut_repository"),
}
ALLOWED_KEYS = {
    "description", "homepage_url", "visibility", "topics", "delete_branch_on_merge",
    "archived", "has_issues", "existing", "workflow_permissions", "actions_can_create_prs",
    "renamed_from",
}
TOPIC = re.compile(r"^[a-z0-9][a-z0-9-]{0,49}$")  # GitHub's topic rule
REPO_NAME = re.compile(r"^[A-Za-z0-9._-]{1,100}$")
SECRET_NAME = re.compile(r"^[A-Z][A-Z0-9_]*$")


def _env(var):
    value = os.environ.get(var)
    if not value:
        pytest.skip(f"{var} not set (run via `nix flake check`)")
    return value


def config_for(org):
    with open(_env(ORGS[org][0])) as f:
        return json.load(f)


def locals_for(org):
    return config_for(org)["locals"]


@pytest.fixture(scope="module")
def github_config():
    return config_for("github")


@pytest.fixture(scope="module")
def github(github_config):
    return github_config["locals"]


@pytest.fixture(scope="module")
def secret_sources(github):
    """Enabled `actions_secret_sources` map compiled into DivitMittal's config.tf.json."""
    assert "actions_secret_sources" in github, "locals.actions_secret_sources missing from GitHub config.tf.json"
    sources = github["actions_secret_sources"]
    assert isinstance(sources, dict), f"locals.actions_secret_sources must be a dict, got {type(sources).__name__}"
    return sources


# ------------------------------------------------------------ compiled config


@pytest.mark.parametrize("org", ORGS)
def test_unit_terraform_and_provider_config(org):
    cfg = config_for(org)
    expected_source = ORGS[org][2]

    tf = cfg.get("terraform", {})
    assert tf.get("required_version"), f"{org}: missing terraform.required_version"
    assert tf.get("backend", {}).get("local", {}).get("path") == "terraform.tfstate", (
        f"{org}: local backend must keep state at terraform.tfstate"
    )

    required_providers = tf.get("required_providers", {})
    sources = {p.get("source") for p in required_providers.values() if isinstance(p, dict)}
    assert expected_source in sources, f"{org}: missing required provider {expected_source!r} (got {sources})"

    for provider_name, provider_cfg in cfg.get("provider", {}).items():
        blocks = provider_cfg if isinstance(provider_cfg, list) else [provider_cfg]
        for block in blocks:
            assert "token" not in block, f"{org}: provider.{provider_name} must read token from env, not Nix"


@pytest.mark.parametrize("org", ORGS)
def test_repository_resources_prevent_destroy(org):
    cfg = config_for(org)
    repo_type = ORGS[org][3]
    repo_resources = cfg.get("resource", {}).get(repo_type, {})
    assert repo_resources, f"{org}: expected at least one {repo_type} resource block"
    for name, resource in repo_resources.items():
        lifecycle = resource.get("lifecycle", {})
        assert lifecycle.get("prevent_destroy") is True, (
            f"{org}: {repo_type}.{name} must set lifecycle.prevent_destroy = true"
        )


def test_github_encryption_config(github_config):
    enc = github_config.get("terraform", {}).get("encryption")
    assert enc, "GitHub unit must enable terraform.encryption"
    assert enc["state"]["enforced"] is True, "default GitHub config must enforce state encryption"
    assert "fallback" not in enc["state"], "default GitHub config must not include plaintext state fallback"
    assert enc["plan"]["enforced"] is True, "GitHub config must enforce plan encryption"


def test_github_actions_secret_data_source(github_config):
    external = github_config.get("data", {}).get("external", {}).get("actions_secret")
    assert external, "GitHub unit must define data.external.actions_secret"
    assert external.get("for_each") == "${local.actions_secret_sources}"
    assert external.get("program") == ["../../scripts/tofu-external-secret"]


# ------------------------------------------------------------ every forge


@pytest.mark.parametrize("org", ORGS)
def test_repo_schema(org):
    repos = locals_for(org).get("repos", {})
    visibilities = ORGS[org][1]
    for name, r in repos.items():
        assert REPO_NAME.match(name), f"{org}/{name}: invalid repository name"
        assert not set(r) - ALLOWED_KEYS, f"{org}/{name}: unknown keys {set(r) - ALLOWED_KEYS} (typo?)"
        assert r.get("visibility") in visibilities, f"{org}/{name}: visibility {r.get('visibility')!r}"
        if not r.get("archived"):
            assert (r.get("description") or "").strip(), f"{org}/{name}: active repo without description"
        if "homepage_url" in r:
            assert r["homepage_url"] == "" or r["homepage_url"].startswith("https://"), f"{org}/{name}: homepage must be empty or https"


@pytest.mark.parametrize("org", ORGS)
def test_repo_names_unique_case_insensitively(org):
    # Forges treat names case-insensitively; two keys differing in case collide on apply.
    names = [n.lower() for n in locals_for(org).get("repos", {})]
    assert len(names) == len(set(names))


# ------------------------------------------------------------ GitHub repos


def test_github_topics_follow_github_rules(github):
    for name, r in github["repos"].items():
        topics = r.get("topics", [])
        assert len(topics) <= 20, f"{name}: GitHub allows at most 20 topics"
        assert len(topics) == len(set(topics)), f"{name}: duplicate topics"
        bad = [t for t in topics if not TOPIC.match(t)]
        assert not bad, f"{name}: invalid topics {bad}"


def test_github_workflow_settings(github):
    for name, r in github["repos"].items():
        assert r.get("workflow_permissions", "read") in {"read", "write"}, name
        assert isinstance(r.get("actions_can_create_prs", True), bool), name
        assert isinstance(r["delete_branch_on_merge"], bool), name


def test_renames_import_an_existing_repo(github):
    # The GitHub repositories module imports a renamed repo under `renamed_from`, then renames it to the key.
    repos = github["repos"]
    lowered = {n.lower() for n in repos}
    for name, r in repos.items():
        old = r.get("renamed_from")
        if old is None:
            continue
        assert REPO_NAME.match(old), f"{name}: invalid renamed_from {old!r}"
        assert old.lower() != name.lower(), f"{name}: renamed_from equals the key"
        assert old.lower() not in lowered, f"{name}: renamed_from {old!r} is also managed as its own repo"
        assert r.get("existing", True), f"{name}: renamed_from needs an existing repo to import"
        assert not r.get("archived"), f"{name}: archived repos are not renamed (ignore_changes = all)"


def test_archived_repos_disable_issues(github):
    for name, r in github["repos"].items():
        if r.get("archived"):
            assert r.get("has_issues") is False, f"{name}: archived repos are read-only; issues just collect noise"


# ------------------------------------------------------------ Actions environments


def environments(github):
    for repo, envs in github.get("actions_environments", {}).items():
        for env, cfg in envs.items():
            yield repo, env, cfg


def test_environments_target_active_managed_repos(github):
    for repo, env, _ in environments(github):
        assert repo in github["repos"], f"{repo}:{env}: repo not managed by forge-tofu"
        assert not github["repos"][repo].get("archived"), f"{repo}:{env}: repo is archived"


def test_secret_and_variable_names(github):
    for repo, env, cfg in environments(github):
        for name in [*cfg.get("secrets", {}), *cfg.get("pending_secrets", {}), *cfg.get("variables", {})]:
            assert SECRET_NAME.match(name), f"{repo}:{env}: {name} is not UPPER_SNAKE_CASE"
            assert not name.startswith("GITHUB_"), f"{repo}:{env}: GitHub rejects names starting with GITHUB_"


def test_pending_entries_are_not_also_active(github):
    for repo, env, cfg in environments(github):
        both = set(cfg.get("secrets", {})) & set(cfg.get("pending_secrets", {}))
        assert not both, f"{repo}:{env}: {both} both active and pending"
        both = set(cfg.get("variables", {})) & set(cfg.get("pending_variables", []))
        assert not both, f"{repo}:{env}: {both} both active and pending"


def test_existing_variables_are_declared_somewhere(github):
    # The actions-environments module only imports existing_variables that are also in `variables`; anything else is a typo.
    for repo, env, cfg in environments(github):
        known = set(cfg.get("variables", {})) | set(cfg.get("pending_variables", []))
        stray = set(cfg.get("existing_variables", [])) - known
        assert not stray, f"{repo}:{env}: existing_variables {stray} not in variables/pending_variables"


def test_every_active_secret_has_an_age_source(github, secret_sources):
    for repo, env, cfg in environments(github):
        for name, source in cfg.get("secrets", {}).items():
            assert source in secret_sources, (
                f"{repo}:{env}:{name} uses source {source!r}, which is not enabled in "
                "locals.actions_secret_sources (terranix/orgs/DivitMittal.nix)"
            )


def test_pending_secrets_have_no_enabled_source(github, secret_sources):
    # Enabling a source while its secret is still pending decrypts a file nothing uses.
    for repo, env, cfg in environments(github):
        for name, source in cfg.get("pending_secrets", {}).items():
            assert source not in secret_sources, f"{repo}:{env}:{name}: source enabled but secret still pending"


def test_every_enabled_source_is_used(github, secret_sources):
    used = {s for _, _, cfg in environments(github) for s in cfg.get("secrets", {}).values()}
    unused = set(secret_sources) - used
    assert not unused, f"locals.actions_secret_sources decrypts unused secrets: {unused}"


def test_secret_sources_are_age_files(secret_sources):
    for key, path in secret_sources.items():
        assert path.endswith(".age") and not path.startswith("/") and ".." not in path, f"{key}: {path}"
