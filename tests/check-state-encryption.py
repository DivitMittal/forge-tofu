"""Check plaintext-state migration, encrypted plans, and the encrypted-only boundary.

Exercises the real `terraform.encryption` blocks compiled by Terranix (default
and plaintext-migration variants) together with `scripts/tofu-key-provider` and
`scripts/read-actions-secret`, without Terragrunt or real age secrets.

usage: check-state-encryption.py <default-config.tf.json> <migration-config.tf.json> <scripts-dir>
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

default_config = json.loads(Path(sys.argv[1]).read_text())
migration_config = json.loads(Path(sys.argv[2]).read_text())
scripts_dir = Path(sys.argv[3])

default_encryption = default_config["terraform"]["encryption"]
migration_encryption = migration_config["terraform"]["encryption"]

assert default_encryption["state"]["enforced"] is True
assert "fallback" not in default_encryption["state"]
assert default_encryption["plan"]["enforced"] is True

assert migration_encryption["state"]["enforced"] is False
assert "unencrypted.migration" in migration_encryption["state"]["fallback"]["method"]
assert migration_encryption["plan"]["enforced"] is True

environment = os.environ.copy()
environment["FORGE_TOFU_STATE_PASSPHRASE"] = "offline-encryption-fixture-passphrase-only"
environment.pop("FORGE_TOFU_PLACEHOLDER_SECRETS", None)

sentinel = "harmless state encryption fixture"


def fixture_document(encryption=None):
    doc = {
        "resource": {
            "terraform_data": {
                "fixture": {
                    "input": sentinel,
                }
            }
        }
    }
    if encryption is not None:
        doc["terraform"] = {"encryption": encryption}
    return json.dumps(doc, indent=2) + "\n"


with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    shutil.copytree(scripts_dir, root / "scripts")
    unit = root / "orgs" / "DivitMittal"
    unit.mkdir(parents=True)
    config = unit / "config.tf.json"

    def run(args, data=None, success=True, env=None):
        result = subprocess.run(
            ["tofu", *args],
            cwd=unit,
            env=environment if env is None else env,
            input=data,
            capture_output=True,
        )
        if success and result.returncode:
            raise RuntimeError(
                "Fixture command failed: " + " ".join(args) + "\n" + result.stderr.decode()
            )
        return result

    # 1. Create a plaintext local state containing the sentinel.
    config.write_text(fixture_document())
    run(["init", "-backend=false"])
    run(["apply", "-auto-approve"])
    state = unit / "terraform.tfstate"
    original = state.read_bytes()
    original_data = json.loads(original)
    assert sentinel.encode() in original, "Baseline plaintext state did not contain sentinel"

    # 2. Migrate plaintext state using the compiled migration encryption block.
    config.write_text(fixture_document(migration_encryption))
    run(["state", "push", "-"], original)
    encrypted = state.read_bytes()
    assert "encryption_version" in json.loads(encrypted)
    assert sentinel.encode() not in encrypted

    # 3. Switch to default enforced encryption: read state and confirm saved plan is encrypted.
    config.write_text(fixture_document(default_encryption))
    restored = json.loads(run(["state", "pull"]).stdout)
    assert restored["resources"] == original_data["resources"]
    assert restored["lineage"] == original_data["lineage"]

    run(["plan", "-out=fixture.plan"])
    assert sentinel.encode() not in (unit / "fixture.plan").read_bytes()

    # 4. Key-provider guardrails: short passphrases and placeholders must be refused.
    short_env = environment.copy()
    short_env["FORGE_TOFU_STATE_PASSPHRASE"] = "too-short"
    assert run(["state", "pull"], success=False, env=short_env).returncode != 0

    placeholder_env = environment.copy()
    placeholder_env.pop("FORGE_TOFU_STATE_PASSPHRASE", None)
    placeholder_env["FORGE_TOFU_PLACEHOLDER_SECRETS"] = "1"
    assert run(["state", "pull"], success=False, env=placeholder_env).returncode != 0

    # 5. Plaintext state must be rejected under default enforced encryption without modification.
    state.write_bytes(original)
    rejected = run(["state", "pull"], success=False)
    assert rejected.returncode != 0, "Default configuration accepted plaintext state"
    assert state.read_bytes() == original, "Rejected read modified existing state"

print("State migration roundtrip, encrypted plans, key-provider guardrails and plaintext rejection passed")
