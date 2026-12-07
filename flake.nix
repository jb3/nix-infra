{
  description = "Personal NixOS infrastructure";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Rail Pulse uses SHA-256 Git object names, which Nix cannot read. The deploy
    # apps export the last commit of the checkout to this folder with `git archive`.
    # See https://github.com/NixOS/nix/issues/9980
    rail-pulse = {
      url = "path:/Users/joe/Projects/Personal/rail/rail_pulse-export";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, disko, agenix, rail-pulse, ... }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      devSystem = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${devSystem};

      # Must match the `rail-pulse` input, because an input URL cannot use a variable.
      railPulseCheckout = "/Users/joe/Projects/Personal/rail/rail_pulse";
      railPulseExport = "${railPulseCheckout}-export";

      deployUser = "joe";
      hosts = {
        odin = "odin.host.jb3.dev";
      };
    in
    {
      nixosConfigurations.odin = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit self; };
        modules = [
          disko.nixosModules.disko
          agenix.nixosModules.default
          ./hosts/odin
          ./modules/common.nix
          ./modules/users.nix
          ./modules/ssh.nix
          ./modules/certificates.nix
          ./modules/nginx/nginx.nix
          ./modules/knot/knot.nix
          ./modules/tor.nix
          ./modules/znc.nix
          ./modules/goaccess.nix
          ./modules/hardening.nix
          rail-pulse.nixosModules.default
          ./modules/rail-pulse.nix
        ];
      };

      # Run from the root of this repository.
      # nix run .#deploy-odin       (switch)
      # nix run .#deploy-odin-boot  (activate on next reboot)
      apps = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          # Exports only committed files, so `.env` never enters the Nix store.
          exportRailPulse = pkgs.writeShellApplication {
            name = "export-rail-pulse";
            runtimeInputs = [ pkgs.git pkgs.gnutar ];
            text = ''
              checkout=${railPulseCheckout}
              ref="''${RAIL_PULSE_REF:-HEAD}"
              revision=$(git -C "$checkout" rev-parse --verify "$ref")
              if [ -n "$(git -C "$checkout" status --porcelain)" ]; then
                echo "warning: rail-pulse has uncommitted changes. The deploy uses $ref only." >&2
              fi
              rm -rf ${railPulseExport}
              mkdir -p ${railPulseExport}
              git -C "$checkout" archive "$revision" | tar -x -C ${railPulseExport}
              echo "$revision" > ${railPulseExport}/REVISION
              echo "rail-pulse $revision"
            '';
          };

          mkDeploy = name: action: {
            type = "app";
            program = "${pkgs.writeShellApplication {
              inherit name;
              runtimeInputs = [ pkgs.nixos-rebuild ];
              text = ''
                ${exportRailPulse}/bin/export-rail-pulse
                nix flake update rail-pulse
                nixos-rebuild ${action} \
                  --flake .#odin \
                  --target-host ${deployUser}@${hosts.odin} \
                  --build-host ${deployUser}@${hosts.odin} \
                  --sudo \
                  "$@"
              '';
            }}/bin/${name}";
          };
        in {
          deploy-odin = mkDeploy "deploy-odin" "switch";
          deploy-odin-boot = mkDeploy "deploy-odin-boot" "boot";
        });

      # nix develop
      devShells = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.mkShell {
            name = "nix-infra";
            packages = [
              pkgs.nixos-rebuild
              agenix.packages.${system}.default
              pkgs.ssh-to-age
            ];
          };
        });
    };
}
