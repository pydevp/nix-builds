# alejandra, the Nix formatter, from its own repository. A template for building another repo's
# flake: take it as an input and re-export the packages to cache.
{
  description = "alejandra (github:kamadorueda/alejandra)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    alejandra = {
      url = "github:kamadorueda/alejandra";
      # Build against current nixpkgs, so its dependencies come from cache.nixos.org.
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    alejandra,
    ...
  }: {
    packages = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"] (system: {
      default = alejandra.packages.${system}.default;
    });
  };
}
