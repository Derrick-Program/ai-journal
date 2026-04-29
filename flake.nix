{
  description = "AI-powered journalctl diagnostic tool (ai-journal)";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    crane.url = "github:ipetkov/crane";
    flake-utils.url = "github:numtide/flake-utils";
    advisory-db = {
      url = "github:rustsec/advisory-db";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, crane, flake-utils, advisory-db, ... }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (pkgs) lib;
        craneLib = crane.mkLib pkgs;
        src = craneLib.cleanCargoSource ./.;
        commonArgs = {
          inherit src;
          strictDeps = true;
          # nativeBuildInputs = [
          #   pkgs.pkg-config
          # ];
          buildInputs = [
            # pkgs.openssl
          ] ++ lib.optionals pkgs.stdenv.isDarwin (with pkgs.darwin.apple_sdk.frameworks; [
            Accelerate
            Security
            SystemConfiguration
            pkgs.libiconv
          ]);

          # OPENSSL_NO_VENDOR = 1; 
        };
        cargoArtifacts = craneLib.buildDepsOnly commonArgs;
        ai-journal = craneLib.buildPackage (commonArgs // {
          inherit cargoArtifacts;
        });
      in
      {
        checks = {
          inherit ai-journal;
          ai-journal-clippy = craneLib.cargoClippy (commonArgs // {
            inherit cargoArtifacts;
            cargoClippyExtraArgs = "--all-targets -- --deny warnings";
          });
          ai-journal-fmt = craneLib.cargoFmt { inherit src; };
          ai-journal-audit = craneLib.cargoAudit { inherit src advisory-db; };
          ai-journal-nextest = craneLib.cargoNextest (commonArgs // {
            inherit cargoArtifacts;
            partitions = 1;
            partitionType = "count";
          });
        };
        packages.default = ai-journal;
        apps.default = flake-utils.lib.mkApp {
          drv = ai-journal;
        };

        devShells.default = craneLib.devShell {
          checks = self.checks.${system};
          packages = [
            pkgs.rust-analyzer
            pkgs.bacon
            pkgs.huggingface-cli
          ];
          shellHook = ''
            export RUST_LOG=info
          '';
        };
      }
    );
}