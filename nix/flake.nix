{
  description = "Tudor's Ubuntu/WSL environment and NixOS/Lix homelab";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs-stable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager-stable.url = "github:nix-community/home-manager/release-26.05";
    home-manager-stable.inputs.nixpkgs.follows = "nixpkgs-stable";
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    rex.inputs.nixpkgs.follows = "nixpkgs";
    hermes-agent.url = "github:NousResearch/hermes-agent/v0.23.1";
    nixpkgs-codex.url = "github:NixOS/nixpkgs/nixos-unstable";
    cliproxyapi.url = "github:omarcresp/cliproxyapi-flake";
    cliproxyapi.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, nixpkgs-stable, nixos-hardware, home-manager, home-manager-stable, ... }@inputs: let
    system = "x86_64-linux";
    unstable = import nixpkgs {
      inherit system;
      overlays = [
        (_: _: { inherit (import inputs.nixpkgs-codex { inherit system; config.allowUnfree = true; }) codex; })
      ];
      config = {
        allowUnfree = true;
        android_sdk.accept_license = true;
      };
    };
    cuda = import nixpkgs {
      inherit system;
      config = {
        allowUnfree = true;
        cudaSupport = true;
      };
    };
    mkHome = { modules, rex }: home-manager.lib.homeManagerConfiguration {
      pkgs = unstable;
      extraSpecialArgs = { inherit unstable cuda; };
      modules = [
        ./home.nix
        inputs.rex.homeManagerModules.default
        {
          home.packages = [ unstable.nh ];
          programs.rex.sshGuard = false;
          services.rex = { enable = true; } // rex;
        }
      ] ++ modules;
    };
    desktopHome = mkHome {
      modules = [ ./comfyui.nix ./wsl-switches.nix ];
      rex = {
        extraListen = [ "http://100.70.0.10:7297" ];
        tailscale = {
          enable = true;
          hostname = "pc-wsl";
        };
        allowAnonymous = true;
      };
    };
    andreiPcHome = mkHome {
      modules = [ ];
      rex.tailscale = {
        enable = true;
        hostname = "andrei-pc";
      };
    };
    guest = name: nixpkgs-stable.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit unstable inputs; };
      modules = [ ./guests/common.nix (./guests + "/${name}.nix") ];
    };
  in {
    packages.${system} = {
      inherit (unstable) nh;
      seedstrem = unstable.callPackage ./pkgs/seedstrem { };
      tokenburnmarket = unstable.callPackage ./pkgs/tokenburnmarket { };
      default = unstable.buildEnv {
        name = "tudor-packages";
        paths = import ./packages.nix { pkgs = unstable; };
        pathsToLink = [ "/bin" ];
      };
    };
    formatter.${system} = unstable.nixfmt;
    checks.${system}.lint = unstable.runCommand "nix-lint" {
      nativeBuildInputs = [ unstable.statix unstable.deadnix ];
    } ''
      statix check ${./.}
      deadnix --fail ${./.}
      touch $out
    '';
    homeConfigurations = {
      "tudor@parnaie" = desktopHome;
      # Preserve existing NH invocations while naming the desktop explicitly.
      tudor = desktopHome;
      "tudor@andrei-pc" = andreiPcHome;
      "user@rpi" = home-manager-stable.lib.homeManagerConfiguration {
        pkgs = import nixpkgs-stable {
          system = "aarch64-linux";
          config.allowUnfreePredicate = pkg: nixpkgs-stable.lib.getName pkg == "ookla-speedtest";
        };
        modules = [ ./hosts/rpi/home.nix ];
      };
    };
    nixosConfigurations = {
      nixos-laptop =nixpkgs-stable.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit unstable inputs; guests = { inherit (self.nixosConfigurations) media cliproxy hermes; }; };
        modules = [
          # No exact MSI Raider GE66 12UGS profile exists upstream.
          nixos-hardware.nixosModules.common-cpu-intel-cpu-only
          nixos-hardware.nixosModules.common-pc-laptop
          nixos-hardware.nixosModules.common-pc-ssd
          "${nixos-hardware}/common/gpu/nvidia/ampere"
          home-manager-stable.nixosModules.home-manager
          ./hosts/nixos-laptop/configuration.nix
          ./hosts/nixos-laptop/hardware-configuration.nix
        ];
      };
      media = guest "media";
      cliproxy = guest "cliproxy";
      hermes = guest "hermes";
    };
  };
}
