{
  description = "NixOS and Home Manager configuration for sx2, msi, tw, wsl, and chie-mac";

  inputs = {
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager";
    llm-agents.inputs.nixpkgs.follows = "nixpkgs";
    llm-agents.url = "github:numtide/llm-agents.nix";
    mcp-servers-nix.inputs.nixpkgs.follows = "nixpkgs";
    mcp-servers-nix.url = "github:natsukium/mcp-servers-nix";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";
    nixos-wsl.url = "github:nix-community/NixOS-WSL";
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixvim.url = "github:nix-community/nixvim";
    # Personal Nixvim configuration, extracted to its own repo (ADR 0001).
    # Provides homeModules.default (used here) and a standalone `nix run` package.
    nvim-config.inputs.nixpkgs.follows = "nixpkgs";
    nvim-config.url = "github:amano-takahisa/nixvim-config";
    # oh-my-pi (omp) coding agent; provides the `programs.omp` home-manager module.
    oh-my-pi.inputs.nixpkgs.follows = "nixpkgs";
    oh-my-pi.url = "github:can1357/oh-my-pi";
    plasma-manager.inputs.home-manager.follows = "home-manager";
    plasma-manager.inputs.nixpkgs.follows = "nixpkgs";
    plasma-manager.url = "github:nix-community/plasma-manager";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
  };

  outputs = { self, nixpkgs, home-manager, nixvim, nvim-config, oh-my-pi, plasma-manager, nixos-wsl, mcp-servers-nix, llm-agents, sops-nix, ... }@inputs:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        config.permittedInsecurePackages = [
          "electron-39.8.10"
        ];
      };
      darwinSystem = "aarch64-darwin";
      darwinPkgs = import nixpkgs {
        system = darwinSystem;
        config.allowUnfree = true;
      };
      supportedPkgs = { ${system} = pkgs; ${darwinSystem} = darwinPkgs; };

      # Common modules for all hosts
      commonModules = [
        ./modules/home-manager/cli-tools
        ./modules/home-manager/common
        ./modules/home-manager/container
        ./modules/home-manager/programming
        ./modules/home-manager/vcs
      ];

      # Host-specific module configurations
      hostModules = {
        # sx2 = commonModules; # No graphics for sx2
        sx2 = commonModules ++ [
          ./modules/home-manager/browser
          ./modules/home-manager/desktop
          nvim-config.homeModules.default
          ./modules/home-manager/security
          ./modules/home-manager/terminal
        ];
        msi = commonModules ++ [
          ./modules/home-manager/ai
          ./modules/home-manager/browser
          ./modules/home-manager/desktop
          nvim-config.homeModules.default
          ./modules/home-manager/geospatial
          ./modules/home-manager/graphics
          ./modules/home-manager/misc
          ./modules/home-manager/office
          ./modules/home-manager/security
          ./modules/home-manager/terminal
        ];
        tw = commonModules ++ [
          ./modules/home-manager/ai
          ./modules/home-manager/browser
          ./modules/home-manager/desktop
          nvim-config.homeModules.default
          ./modules/home-manager/geospatial
          ./modules/home-manager/graphics
          ./modules/home-manager/misc
          ./modules/home-manager/mozc
          ./modules/home-manager/office
          ./modules/home-manager/security
          ./modules/home-manager/terminal
        ];
        wsl = commonModules ++ [
          ./modules/home-manager/ai-wsl
          nvim-config.homeModules.default
          ./modules/home-manager/geospatial-wsl
          ./modules/home-manager/graphics-wsl
          ./modules/home-manager/misc-wsl
          ./modules/home-manager/terminal-wsl
        ];
      };

      lib = nixpkgs.lib;

      # Common extraSpecialArgs for home-manager
      hmExtraSpecialArgs = {
        inherit llm-agents mcp-servers-nix oh-my-pi;
      };

      # Common home-manager modules
      hmCommonModules = hostName:
        hostModules.${hostName} ++ [
          sops-nix.homeManagerModules.sops
        ] ++ lib.optionals (hostName != "wsl") [
          plasma-manager.homeModules.plasma-manager
        ] ++ [{
          home.stateVersion = "25.05";
        }];

      # Helper function to create NixOS home-manager integration
      mkHomeManager = hostName: {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.extraSpecialArgs = hmExtraSpecialArgs;
        home-manager.users.takahisa = {
          imports = hmCommonModules hostName;
        };
      };

      # Helper function to create standalone home-manager configuration
      mkHomeManagerConfiguration = hostName: home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = hmExtraSpecialArgs;
        modules = hmCommonModules hostName;
      };

    in
    {
      # Formatter for `nix fmt` - uses treefmt.toml in project root
      formatter.${system} = pkgs.treefmt;
      formatter.${darwinSystem} = darwinPkgs.treefmt;

      # Use the same pinned Home Manager for evaluation and activation.
      packages = lib.mapAttrs
        (system: _: {
          home-manager = home-manager.packages.${system}.home-manager;
        })
        supportedPkgs;

      nixosConfigurations = {
        # sx2: Desktop without graphics tools
        sx2 = nixpkgs.lib.nixosSystem {
          modules = [
            {
              nixpkgs.hostPlatform = system;
            }
            ./hosts/sx2/configuration.nix
            home-manager.nixosModules.home-manager
            sops-nix.nixosModules.sops
            (mkHomeManager "sx2")
          ];
        };

        # msi: Full-featured desktop
        msi = nixpkgs.lib.nixosSystem {
          modules = [
            {
              nixpkgs.hostPlatform = system;
            }
            ./hosts/msi/configuration.nix
            home-manager.nixosModules.home-manager
            sops-nix.nixosModules.sops
            (mkHomeManager "msi")
          ];
        };

        tw = nixpkgs.lib.nixosSystem {
          modules = [
            ./hosts/tw/configuration.nix
            sops-nix.nixosModules.sops
          ];
        };

        # wsl: Terminal-focused WSL environment
        wsl = nixpkgs.lib.nixosSystem {
          modules = [
            {
              nixpkgs.hostPlatform = system;
            }
            nixos-wsl.nixosModules.wsl
            ./hosts/wsl/configuration.nix
            home-manager.nixosModules.home-manager
            sops-nix.nixosModules.sops
            (mkHomeManager "wsl")
          ];
        };
      };

      # Standalone home-manager configurations
      homeConfigurations = {
        "takahisa@sx2" = mkHomeManagerConfiguration "sx2";
        "takahisa@msi" = mkHomeManagerConfiguration "msi";
        "takahisa@tw" = mkHomeManagerConfiguration "tw";
        "takahisa@wsl" = mkHomeManagerConfiguration "wsl";
        "takahisa@chie-mac" = home-manager.lib.homeManagerConfiguration {
          pkgs = darwinPkgs;
          extraSpecialArgs = hmExtraSpecialArgs;
          modules = [
            ./hosts/chie-mac/home.nix
            nvim-config.homeModules.default
          ];
        };
      };

      devShells = lib.mapAttrs
        (_: pkgs: {
          default = pkgs.mkShell {
            packages = with pkgs; [
              # pre-commit and formatters
              nixpkgs-fmt
              prettier
              pre-commit
              ruff
              shfmt
              sops
              treefmt

              # Nix LSP
              nixd
            ];
          };
        })
        supportedPkgs;
    };
}
