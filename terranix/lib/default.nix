## Shared Terranix library modules for forge-tofu units.
## Import `../lib` from any `terranix/orgs/<Unit>.nix` file to configure:
##   - `forge.unit`      — local backend and required OpenTofu version
##   - `forge.providers` — Nix-pinned required_providers and provider blocks
##   - `forge.encryption` — OpenTofu AES-GCM + PBKDF2 state/plan encryption
{
  imports = [
    ./unit.nix
    ./providers.nix
    ./encryption.nix
  ];
}
