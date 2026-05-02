{
  description = "Ticket - A CLI tool for generating and printing styled tickets to a escpos printer";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
    naersk = {
      url = "github:nix-community/naersk";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {self, ...} @ inputs: let
    supportedSystems = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
    forEachSupportedSystem = f:
      inputs.nixpkgs.lib.genAttrs supportedSystems (
        system:
          f {
            inherit system;
            pkgs = import inputs.nixpkgs {
              inherit system;
              overlays = [
                inputs.self.overlays.default
              ];
            };
          }
      );

    additionalTargets = [
      "armv7-unknown-linux-gnueabihf"
      "armv7-unknown-linux-musleabihf"
      "aarch64-unknown-linux-musl"
    ];
  in {
    overlays.default = final: prev: {
      rustToolchain = with inputs.fenix.packages.${prev.stdenv.hostPlatform.system};
        combine (
          [
            stable.clippy
            stable.rustc
            stable.cargo
            stable.rustfmt
            stable.rust-src
          ]
          ++ (
            builtins.map (e: targets.${e}.stable.rust-std) additionalTargets
          )
        );
    };

    devShells = forEachSupportedSystem (
      {
        pkgs,
        system,
      }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            rustToolchain
            openssl
            pkg-config
            cargo-deny
            cargo-edit
            cargo-watch
            rust-analyzer
            self.formatter.${system}
            cargo-zigbuild
            zig
            zls
          ];

          env = {
            # Required by rust-analyzer
            RUST_SRC_PATH = "${pkgs.rustToolchain}/lib/rustlib/src/rust/library";
          };
        };
      }
    );

    packages = forEachSupportedSystem ({
      pkgs,
      system,
    }: {
      default = self.packages.${system}.ticket;
      ticket = pkgs.callPackage ./nix/package.nix {};
    });

    homeManagerModules = {
      default = self.homeManagerModules.ticket;
      ticket = import ./nix/flake-hm-module.nix self;
    };

    formatter = forEachSupportedSystem ({pkgs, ...}: pkgs.alejandra);
  };
}
