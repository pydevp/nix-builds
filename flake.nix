# Everything CI builds and pushes to the dlpipe Nix cache: each package in `packages` is one
# build job (.github/workflows/build.yml), skipped when the cache or cache.nixos.org already has it.
#
# To add a target:
#   - a package of our own: drop pkgs/<name>.nix (a nixpkgs-style function); it becomes .#<name>.
#   - another repo's flake: add an input below, then a line in `external`, and run
#     `nix flake lock`. The scheduled refresh (`nix flake update`) then rebuilds it whenever that
#     repo, or nixpkgs, has moved on.
{
  description = "Builds cached in the dlpipe Nix cache";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    alejandra.url = "github:kamadorueda/alejandra";
    alejandra.inputs.nixpkgs.follows = "nixpkgs";

    # some-tool.url = "github:owner/some-tool";
    # Optional: build it against our nixpkgs, so its dependencies come from cache.nixos.org.
    # some-tool.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs @ {nixpkgs, ...}: let
    inherit (nixpkgs) lib;
    # CI builds x86_64-linux (the pinned dlpipe-nix-cache push tool is x86_64-linux).
    systems = ["x86_64-linux" "aarch64-linux"];
    forAll = f: lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
  in {
    packages = forAll (system: pkgs: let
      # pkgs/<name>.nix -> <name>
      local = lib.mapAttrs' (file: _:
        lib.nameValuePair (lib.removeSuffix ".nix" file) (pkgs.callPackage ./pkgs/${file} {}))
      (lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".nix" n) (builtins.readDir ./pkgs));

      # name = inputs.<input>.packages.${system}.<package>;
      external = {
        alejandra = inputs.alejandra.packages.${system}.default;
        # some-tool = inputs.some-tool.packages.${system}.default;
      };
    in
      local // external);
  };
}
