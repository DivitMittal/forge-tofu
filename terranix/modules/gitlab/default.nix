## Shared GitLab Terranix modules (flattened root resources, imports, moved blocks, outputs).
{
  imports = [
    ./repositories.nix
    ./branch-protection.nix
  ];
}
