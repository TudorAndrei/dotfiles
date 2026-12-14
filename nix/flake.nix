{
  description = "Tudor's Ubuntu/WSL environment and NixOS/Lix homelab";

  # Binary cache for llm-agents.nix. Home Manager also writes it to nix.conf,
  # but only after a switch, so the first build needs it from here.
  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager-stable.url = "github:nix-community/home-manager/release-26.11";
    home-manager-stable.inputs.nixpkgs.follows = "nixpkgs-stable";
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    rex.inputs.nixpkgs.follows = "nixpkgs";
    cliproxyapi.url = "github:omarcresp/cliproxyapi-flake";
    quadlet-nix.url = "github:SEIAROTg/quadlet-nix";
    # Private repository: fetched over SSH with the GitHub key of the user.
    ouro.url = "git+ssh://git@github.com/flowcopilot/ouro";
    cliproxyapi.inputs.nixpkgs.follows = "nixpkgs";
    # AI coding agents, updated daily. Do not make it follow nixpkgs:
    # cache.numtide.com has builds only for its own nixpkgs pin.
    llm-agents.url = "github:numtide/llm-agents.nix";
    hermes-agent.url = "github:NousResearch/hermes-agent";
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-stable,
      nixos-hardware,
      home-manager,
      home-manager-stable,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      unstable = import nixpkgs {
        inherit system;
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
      mkHome =
        { modules, rex }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = unstable;
          extraSpecialArgs = {
            inherit unstable cuda;
            llm-agents = inputs.llm-agents.packages.${system};
          };
          modules = [
            ./home.nix
            inputs.rex.homeManagerModules.default
            {
              programs.rex.sshGuard = false;
              services.rex = {
                enable = true;
              }
              // rex;
            }
          ]
          ++ modules;
        };
      desktopHome = mkHome {
        modules = [
          ./comfyui.nix
          ./wsl-switches.nix
        ];
        rex = {
          extraListen = [ "http://100.70.0.10:7297" ];
          tailscale = {
            enable = true;
            hostname = "pc-wsl";
          };
          allowAnonymous = true;
        };
      };
      arbitVmHome = mkHome {
        modules = [
          {
            xdg.configFile."nix/nix.conf".text = ''
              extra-substituters = https://cache.numtide.com
              extra-trusted-public-keys = niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
            '';
          }
        ];
        rex = {
          extraListen = [ "tailnet://:7297" ];
          extraArgs = [ "--tailnet-allow-identified" ];
        };
      };
    in
    {
      packages.${system} = {
        inherit (unstable) nh;
        tokenburnmarket = unstable.callPackage ./pkgs/tokenburnmarket { };
        default = unstable.buildEnv {
          name = "tudor-packages";
          paths = import ./packages.nix { pkgs = unstable; };
          pathsToLink = [ "/bin" ];
        };
      };
      formatter.${system} = unstable.nixfmt-tree;
      checks.${system}.lint =
        unstable.runCommand "nix-lint"
          {
            nativeBuildInputs = [
              unstable.statix
              unstable.deadnix
            ];
          }
          ''
            statix check ${./.}
            deadnix --fail ${./.}
            touch $out
          '';
      homeConfigurations = {
        "tudor@parnaie" = desktopHome;
        "tudor@arbit-vm" = arbitVmHome;
        "user@rpi" = home-manager-stable.lib.homeManagerConfiguration {
          pkgs = import nixpkgs-stable {
            system = "aarch64-linux";
            config.allowUnfreePredicate = pkg: nixpkgs-stable.lib.getName pkg == "ookla-speedtest";
          };
          modules = [ ./hosts/rpi/home.nix ];
        };
      };
      nixosConfigurations = {
        nixos-laptop = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit unstable inputs; };
          modules = [
            # No exact MSI Raider GE66 12UGS profile exists upstream.
            nixos-hardware.nixosModules.common-cpu-intel-cpu-only
            nixos-hardware.nixosModules.common-pc-laptop
            nixos-hardware.nixosModules.common-pc-ssd
            "${nixos-hardware}/common/gpu/nvidia/ampere"
            home-manager.nixosModules.home-manager
            inputs.quadlet-nix.nixosModules.quadlet
            ./hosts/nixos-laptop/configuration.nix
            ./hosts/nixos-laptop/hardware-configuration.nix
          ];
        };
      };
    };
}
