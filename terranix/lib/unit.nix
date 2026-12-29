## Common unit configuration: local state backend and OpenTofu version floor.
## Replaces the old `root.hcl` remote_state + required_version generate blocks.
{
  config,
  lib,
  ...
}: let
  cfg = config.forge.unit;
in {
  options.forge.unit = {
    name = lib.mkOption {
      type = lib.types.str;
      description = "Unit directory name under orgs/ (e.g. \"DivitMittal\").";
    };

    requiredVersion = lib.mkOption {
      type = lib.types.str;
      default = ">= 1.10";
      description = "OpenTofu required_version constraint.";
    };

    statePath = lib.mkOption {
      type = lib.types.str;
      default = "terraform.tfstate";
      description = "Local backend state path, relative to orgs/<Unit>/ when invoked via tofu -chdir=orgs/<Unit>.";
    };
  };

  config = {
    _meta.unit = cfg.name;

    terraform = {
      required_version = cfg.requiredVersion;
      backend.local.path = cfg.statePath;
    };
  };
}
