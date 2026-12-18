{
  description = "Granular Modular Secure NixOS Flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, lanzaboote, ... }@inputs: {
    # `nix fmt` formats every .nix file in the repo with nixfmt (RFC style).
    formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

    # `nix flake check` already evaluates this system's toplevel; this alias
    # makes `nix build .#checks.x86_64-linux.secure-desktop` do a full build.
    checks.x86_64-linux.secure-desktop =
      self.nixosConfigurations."secure-desktop".config.system.build.toplevel;

    nixosConfigurations."secure-desktop" = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      # Lets modules take `inputs` as an argument if they ever need a flake input.
      specialArgs = { inherit inputs; };
      modules = [
        ./hardware-configuration.nix
        ./configuration.nix
        lanzaboote.nixosModules.lanzaboote
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          # Move a pre-existing dotfile aside instead of failing activation.
          home-manager.backupFileExtension = "hm-backup";
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.rybro = import ./home.nix;
        }
      ];
    };
  };
}
