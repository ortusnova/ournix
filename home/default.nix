{ plasma-manager, ... }:

{
  imports = [
    plasma-manager.homeModules.plasma-manager
    ./shell.nix
    ./plasma.nix
  ];

  home.stateVersion = "26.11";
  programs.home-manager.enable = true;
}
