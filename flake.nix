{
  description = "NixOS 26.11 (Zokor) desktop & server flake for ThinkPad P1 Gen 7 and Taichi inference server";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    kde-kwin = {
      url = "git+file:///home/brian/dev/kde-kwin";
      flake = false;
    };

    kde-task-manager = {
      url = "git+file:///home/brian/dev/kde-task-manager";
      flake = false;
    };

    radiance = {
      url = "git+https://codeberg.org/StillDeadcode/radiance.git?rev=9daa52a91e309dd98982d2e9cb3209eae2bbc734";
      flake = false;
    };

    homelab = {
      url = "git+file:///home/brian/dev/homelab?ref=master";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, home-manager, plasma-manager, disko, kde-kwin, kde-task-manager, radiance, homelab, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      specialArgs = { inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager radiance homelab; };
    in
    {
      nixosConfigurations = {
        p1-iso = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            ./hosts/p1-iso
          ];
        };

        p1-vm = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            disko.nixosModules.disko
            ./hosts/p1-vm
          ];
        };

        taichi = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            disko.nixosModules.disko
            ./hosts/taichi
          ];
        };

        taichi-iso = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            ./hosts/taichi-iso
          ];
        };
      };

      packages.${system} = {
        iso = self.nixosConfigurations.p1-iso.config.system.build.isoImage;
        taichi-iso = self.nixosConfigurations.taichi-iso.config.system.build.isoImage;
        default = self.packages.${system}.iso;
        radiance = pkgs.callPackage ./pkgs/radiance.nix {
          radianceSrc = radiance;
        };
        smolvm = pkgs.callPackage ./pkgs/smolvm.nix { };
      };
    };
}
