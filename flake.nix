{
  description = "NixOS 26.11 (Zokor) desktop ISO and workstation flake for ThinkPad P1 Gen 7";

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
  };

  outputs = { self, nixpkgs, home-manager, plasma-manager, disko, kde-kwin, kde-task-manager, ... }:
    let
      system = "x86_64-linux";
      specialArgs = { inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager; };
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
      };

      packages.${system} = {
        iso = self.nixosConfigurations.p1-iso.config.system.build.isoImage;
        default = self.packages.${system}.iso;
      };
    };
}
