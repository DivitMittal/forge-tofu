## OpenTofu state and plan encryption (AES-GCM + PBKDF2 chained to an external
## key provider backed by scripts/read-actions-secret).
##
## Keeping key_provider.pbkdf2.state preserves metadata compatibility with
## existing states encrypted under the previous passphrase-variable setup.
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.encryption;
in {
  options.forge.encryption = {
    enable = lib.mkEnableOption "OpenTofu AES-GCM + PBKDF2 state and plan encryption";

    passphraseSourceKey = lib.mkOption {
      type = lib.types.str;
      default = "tofu_state_passphrase";
      description = "Logical source key passed to scripts/tofu-key-provider.";
    };

    passphraseSecretPath = lib.mkOption {
      type = lib.types.str;
      default = "forge/tofu/github-state-passphrase.age";
      description = "Relative path inside infra-nixCfg-secrets/secrets/ for the passphrase age file.";
    };

    passphraseOverrideEnv = lib.mkOption {
      type = lib.types.str;
      default = "FORGE_TOFU_STATE_PASSPHRASE";
      description = "Environment variable that overrides agenix decryption (used by tests and offline migration).";
    };

    keyProviderScript = lib.mkOption {
      type = lib.types.str;
      default = "../../scripts/tofu-key-provider";
      description = "Path to the external key provider script, relative to orgs/<Unit>/.";
    };

    allowPlaintextStateMigration = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Allow reading an unencrypted state once while encrypting all writes (migration mode).";
    };
  };

  config = lib.mkIf cfg.enable {
    terraform.encryption = {
      key_provider = {
        external.passphrase = {
          command = [
            cfg.keyProviderScript
            cfg.passphraseSourceKey
            cfg.passphraseSecretPath
            cfg.passphraseOverrideEnv
          ];
        };
        pbkdf2.state = {
          chain = "\${key_provider.external.passphrase}";
        };
      };

      method =
        {
          aes_gcm.state = {
            keys = "key_provider.pbkdf2.state";
          };
        }
        // lib.optionalAttrs cfg.allowPlaintextStateMigration {
          unencrypted.migration = {};
        };

      state =
        {
          method = "method.aes_gcm.state";
          enforced = !cfg.allowPlaintextStateMigration;
        }
        // lib.optionalAttrs cfg.allowPlaintextStateMigration {
          fallback = {
            method = "method.unencrypted.migration";
          };
        };

      plan = {
        method = "method.aes_gcm.state";
        enforced = true;
      };
    };
  };
}
