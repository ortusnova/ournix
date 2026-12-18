{ lib, tier1Allowlist, tier1ThemeAllowlist }:

let
  loadCategory = dir: names:
    lib.listToAttrs (
      map (name:
        let unit = import (dir + "/${name}.nix");
        in {
          inherit name;
          value = unit;
        }
      ) names
    );

  quirks = loadCategory ../catalog/quirks [
    "amd-x3d"
    "apple-hid-pc-layout"
    "intel-wifi7-disable-be"
    "intel-btusb-no-autosuspend"
    "intel-i915-meteorlake-psr"
    "lid-no-wakeup"
    "nvidia-rtd3-laptop"
  ];

  machines = loadCategory ../catalog/machines [
    "thinkpad-p1-gen7"
    "asrock-x870-taichi"
    "apple-silicon-mac"
    "generic-laptop"
    "generic-desktop"
    "vm"
  ];

  platforms = loadCategory ../catalog/platforms [
    "x86_64-systemd-boot"
    "x86_64-limine"
    "x86_64-grub-vm"
    "aarch64-systemd-boot"
    "aarch64-grub-vm"
    "apple-silicon"
  ];

  compute = loadCategory ../catalog/compute [
    "amd-vulkan"
    "amd-rocm"
    "amd-rocm-10-1"
    "apple-asahi-vulkan"
    "intel-vulkan"
    "nvidia-vulkan"
    "nvidia-cuda"
  ];

  modules = loadCategory ../catalog/modules [
    "core"
    "dev-tools"
    "dev-toolchains"
    "dev-services"
    "containers"
    "recovery-tools"
    "server-base"
    "server-inference"
    "radiance-inference"
    "server-build-tools"
  ];

  profiles = loadCategory ../catalog/profiles [
    "workstation-dev"
    "headless-server"
    "llm-inference"
    "llm-inference-amd-radiance"
  ];

  wms = loadCategory ../catalog/wms [
    "kwin"
    "kwin-arches-patched"
    "niri"
    "hyprland"
    "none"
  ];

  shells = loadCategory ../catalog/shells [
    "plasma-top-3col"
    "plasma-minimal"
    "waybar-fuzzel-mako"
    "terminal-tmux-zsh"
  ];

  themes = loadCategory ../catalog/themes [
    "arches-breeze"
    "midnight-breeze"
    "nord-frost"
    "catppuccin-mocha"
    "gruvbox-dark"
  ];

  art = loadCategory ../catalog/art [
    "arches-breeze-3col"
    "midnight-plasma"
    "nord-niri-minimal"
    "catppuccin-hyprland"
    "minimal-terminal"
  ];

  diskLayouts = loadCategory ../catalog/disk-layouts [
    "single-disk-ext4"
    "single-disk-btrfs"
    "llm-workstation"
    "taichi-dualboot"
  ];

  units = {
    inherit quirks machines platforms compute modules profiles wms shells themes art diskLayouts;
  };

  stripUnit = u: u.meta;

  catalogData = {
    version = 2;
    name = "Ournix";
    quirks = map stripUnit (builtins.attrValues quirks);
    machines = map stripUnit (builtins.attrValues machines);
    platforms = map stripUnit (builtins.attrValues platforms);
    compute = map stripUnit (builtins.attrValues compute);
    modules = map stripUnit (builtins.attrValues modules);
    profiles = map stripUnit (builtins.attrValues profiles);
    wms = map stripUnit (builtins.attrValues wms);
    shells = map stripUnit (builtins.attrValues shells);
    themes = map stripUnit (builtins.attrValues themes);
    art = map stripUnit (builtins.attrValues art);
    diskLayouts = map stripUnit (builtins.attrValues diskLayouts);
    inherit tier1Allowlist tier1ThemeAllowlist;
  };

  exportNixosModules = catSet:
    lib.mapAttrs (_name: u: u.nixosModule) (
      lib.filterAttrs (_name: u: u ? nixosModule) catSet
    );

  exportHomeModules = catSet:
    lib.mapAttrs (_name: u: u.homeModule) (
      lib.filterAttrs (_name: u: u ? homeModule) catSet
    );

  nixosModules = {
    quirks = exportNixosModules quirks;
    machines = exportNixosModules machines;
    platforms = exportNixosModules platforms;
    compute = exportNixosModules compute;
    modules = exportNixosModules modules;
    profiles = exportNixosModules profiles;
    wms = exportNixosModules wms;
    shells = exportNixosModules shells;
    art = exportNixosModules art;
  };

  homeModules = {
    machines = exportHomeModules machines;
    shells = exportHomeModules shells;
    themes = exportHomeModules themes;
    art = exportHomeModules art;
  };

  exportedDiskoLayouts = lib.mapAttrs (_name: u: u.diskoFn) diskLayouts;
in
{
  inherit
    units
    catalogData
    nixosModules
    homeModules
    ;
  diskoLayouts = exportedDiskoLayouts;
}
