{
  description = "Ournix — Modular multi-axis, multi-arch NixOS distro builder, hardware quirks catalog, and Desktop Art hub";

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
      url = "git+https://codeberg.org/StillDeadcode/radiance.git?rev=fb0b4a3cfdf4f810592f1bdb3d02dd1f10fa8949";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, home-manager, plasma-manager, disko, kde-kwin, kde-task-manager, radiance, ... }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      pkgsFor = system: import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      ournixLib = import ./lib {
        inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager radiance;
      };

      specialArgs = {
        inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager radiance;
      };

      catalogJsonFor = system:
        (pkgsFor system).writeText "ournix-catalog.json" (builtins.toJSON ournixLib.catalogData);
    in
    {
      catalog = ournixLib.catalogData;

      lib = {
        inherit (ournixLib)
          mkSystem
          mkGenericIso
          tier1ArtToModules
          tier1Allowlist
          tier1ThemeToUnit
          tier1ThemeAllowlist
          ;
      };

      inherit (ournixLib)
        nixosModules
        homeModules
        diskoLayouts
        ;

      nixosConfigurations = {
        p1-iso = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          inherit specialArgs;
          modules = [ ./hosts/p1-iso ];
        };

        p1-vm = ournixLib.mkSystem {
          hostname = "p1-vm";
          platform = "x86_64-grub-vm";
          machine = "vm";
          profile = "workstation-dev";
          art = "arches-breeze-3col";
          diskLayout = "single-disk-ext4";
          diskDevices = { root = "/dev/vda"; };
          users.brian = {
            initialPassword = "changeme";
            extraGroups = [ "wheel" "networkmanager" "video" "input" "podman" ];
          };
          extraNixosModules = [
            { workstation.libvirt.enable = false; }
          ];
        };

        # Clean reference headless VM targets used by automated E2E installation tests
        ournix-e2e-vm = ournixLib.mkSystem {
          hostname = "ournix-e2e";
          platform = "x86_64-grub-vm";
          machine = "vm";
          profile = "headless-server";
          art = "minimal-terminal";
          diskLayout = "single-disk-ext4";
          diskDevices = { root = "/dev/vda"; };
          users.brian = {
            initialPassword = "changeme";
            sshKeys = [ ];
          };
        };

        ournix-e2e-vm-aarch64 = ournixLib.mkSystem {
          hostname = "ournix-e2e";
          platform = "aarch64-grub-vm";
          machine = "vm";
          profile = "headless-server";
          art = "minimal-terminal";
          diskLayout = "single-disk-ext4";
          diskDevices = { root = "/dev/vda"; };
          users.brian = {
            initialPassword = "changeme";
            sshKeys = [ ];
          };
        };

        # Reference Apple Silicon workstation configuration (pair with nixos-apple-silicon for bare metal)
        apple-silicon-workstation = ournixLib.mkSystem {
          hostname = "apple-silicon";
          platform = "apple-silicon";
          machine = "apple-silicon-mac";
          quirks = [ "apple-hid-pc-layout" ];
          compute = [ "apple-asahi-vulkan" ];
          profile = "workstation-dev";
          art = "midnight-plasma";
          users.brian = {
            initialPassword = "changeme";
            sshKeys = [ ];
          };
          # Apple Silicon installs into an existing Asahi-prepared partition rather than
          # running destructive whole-disk disko layouts.
          extraNixosModules = [
            {
              fileSystems."/" = {
                device = "/dev/disk/by-label/ournix-root";
                fsType = "btrfs";
                options = [ "subvol=@" "compress=zstd" "noatime" ];
              };
              fileSystems."/boot" = {
                device = "/dev/disk/by-label/EFI";
                fsType = "vfat";
              };
            }
          ];
        };

        # Generic Ournix Live Installer ISOs (x86_64 and aarch64)
        ournix-generic-iso = ournixLib.mkGenericIso {
          system = "x86_64-linux";
          wizardPkg = self.packages.x86_64-linux.ournix-wizard;
          catalogJsonPkg = catalogJsonFor "x86_64-linux";
        };

        ournix-generic-iso-aarch64 = ournixLib.mkGenericIso {
          system = "aarch64-linux";
          wizardPkg = self.packages.aarch64-linux.ournix-wizard;
          catalogJsonPkg = catalogJsonFor "aarch64-linux";
        };

        # Automated QEMU E2E test ISOs (same generic ISO + throwaway test SSH key)
        ournix-e2e-iso = ournixLib.mkGenericIso {
          system = "x86_64-linux";
          wizardPkg = self.packages.x86_64-linux.ournix-wizard;
          catalogJsonPkg = catalogJsonFor "x86_64-linux";
          sshAuthorizedKeys = [ (builtins.readFile ./scripts/e2e-test-key.pub) ];
        };

        ournix-e2e-iso-aarch64 = ournixLib.mkGenericIso {
          system = "aarch64-linux";
          wizardPkg = self.packages.aarch64-linux.ournix-wizard;
          catalogJsonPkg = catalogJsonFor "aarch64-linux";
          sshAuthorizedKeys = [ (builtins.readFile ./scripts/e2e-test-key.pub) ];
        };
      };

      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          isX86 = system == "x86_64-linux";
          genericIsoConfig =
            if isX86 then self.nixosConfigurations.ournix-generic-iso
            else self.nixosConfigurations.ournix-generic-iso-aarch64;
          e2eIsoConfig =
            if isX86 then self.nixosConfigurations.ournix-e2e-iso
            else self.nixosConfigurations.ournix-e2e-iso-aarch64;
        in
        {
          catalog-json = catalogJsonFor system;
          ournix-wizard = pkgs.callPackage ./pkgs/ournix-wizard.nix { };
          generic-iso = genericIsoConfig.config.system.build.isoImage;
          e2e-iso = e2eIsoConfig.config.system.build.isoImage;
          default =
            if isX86 then self.nixosConfigurations.p1-iso.config.system.build.isoImage
            else genericIsoConfig.config.system.build.isoImage;
        }
        // nixpkgs.lib.optionalAttrs isX86 {
          iso = self.nixosConfigurations.p1-iso.config.system.build.isoImage;
          rocm-10-1 = pkgs.callPackage ./pkgs/rocm-10.1.nix { };
          radiance = pkgs.callPackage ./pkgs/radiance.nix {
            radianceSrc = radiance;
            rocm = self.packages.${system}.rocm-10-1;
          };
          smolvm = pkgs.callPackage ./pkgs/smolvm.nix { };
        }
      );

      checks = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          catalogJson = catalogJsonFor system;

          conflictTest = builtins.tryEval (
            (ournixLib.mkSystem {
              hostname = "conflict-test";
              platform = "x86_64-systemd-boot";
              compute = [ "nvidia-vulkan" "nvidia-cuda" ];
            }).config.system.build.toplevel.drvPath
          );

          platformMismatchTest = builtins.tryEval (
            (ournixLib.mkSystem {
              hostname = "arch-mismatch-test";
              platform = "aarch64-systemd-boot";
              compute = [ "nvidia-cuda" ];
            }).config.system.build.toplevel.drvPath
          );

          tier1Valid = ournixLib.tier1ArtToModules {
            id = "test-art";
            name = "Test Art";
            desktop = "plasma6";
            apps = [ "firefox" "alacritty" "konsole" ];
          };

          tier1InvalidTest = builtins.tryEval (
            (ournixLib.tier1ArtToModules {
              id = "bad-art";
              name = "Bad Art";
              desktop = "plasma6";
              apps = [ "evil-unlisted-pkg" ];
            }).meta.id
          );

          wmShellIncompatibleTest = builtins.tryEval (
            (ournixLib.mkSystem {
              hostname = "incompatible-wm-shell";
              platform = "x86_64-systemd-boot";
              wm = "niri";
              shell = "plasma-top-3col";
            }).config.system.build.toplevel.drvPath
          );

          tier1ThemeValid = ournixLib.tier1ThemeToUnit {
            id = "test-theme";
            name = "Test Theme";
            polarity = "dark";
            palette = {
              bg = "#111827";
              surface = "#1f2937";
              fg = "#f9fafb";
              muted = "#9ca3af";
              accent = "#38bdf8";
              accent2 = "#818cf8";
              success = "#34d399";
              warning = "#fbbf24";
              urgent = "#f87171";
            };
          };

          tier1ThemeInvalidTest = builtins.tryEval (
            (ournixLib.tier1ThemeToUnit {
              id = "bad-theme";
              palette.bg = "not-a-hex-color";
            }).meta.id
          );

          rocmConflictTest = builtins.tryEval (
            (ournixLib.mkSystem {
              hostname = "rocm-conflict-test";
              platform = "x86_64-systemd-boot";
              compute = [ "amd-rocm" "amd-rocm-10-1" ];
            }).config.system.build.toplevel.drvPath
          );

          radianceRequiresRocm10Test = builtins.tryEval (
            (ournixLib.mkSystem {
              hostname = "radiance-missing-rocm10";
              platform = "x86_64-systemd-boot";
              profile = "llm-inference-amd-radiance";
              compute = [ "amd-vulkan" ];
            }).config.system.build.toplevel.drvPath
          );
        in
        {
          catalog-check = pkgs.runCommand "ournix-catalog-check" { } ''
            test -s ${catalogJson}
            ${pkgs.python3}/bin/python3 -m json.tool ${catalogJson} > /dev/null
            ${if !conflictTest.success then "" else "echo 'Expected conflict test to fail' && exit 1"}
            ${if !platformMismatchTest.success then "" else "echo 'Expected platform mismatch test to fail' && exit 1"}
            ${if tier1Valid.meta.id == "test-art" then "" else "echo 'Tier1 valid art failed' && exit 1"}
            ${if !tier1InvalidTest.success then "" else "echo 'Expected invalid tier1 app to fail' && exit 1"}
            ${if !wmShellIncompatibleTest.success then "" else "echo 'Expected incompatible WM+shell test to fail' && exit 1"}
            ${if tier1ThemeValid.meta.id == "test-theme" then "" else "echo 'Tier1 valid theme failed' && exit 1"}
            ${if !tier1ThemeInvalidTest.success then "" else "echo 'Expected invalid tier1 theme to fail' && exit 1"}
            ${if !rocmConflictTest.success then "" else "echo 'Expected amd-rocm + amd-rocm-10-1 conflict test to fail' && exit 1"}
            ${if !radianceRequiresRocm10Test.success then "" else "echo 'Expected llm-inference-amd-radiance without amd-rocm-10-1 to fail' && exit 1"}
            touch $out
          '';
        }
        // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          eval-p1-vm = pkgs.writeText "eval-p1-vm"
            (builtins.unsafeDiscardStringContext self.nixosConfigurations.p1-vm.config.system.build.toplevel.drvPath);
          eval-e2e-vm = pkgs.writeText "eval-e2e-vm"
            (builtins.unsafeDiscardStringContext self.nixosConfigurations.ournix-e2e-vm.config.system.build.toplevel.drvPath);
          eval-llm-inference-amd-radiance = pkgs.writeText "eval-llm-inference-amd-radiance"
            (builtins.unsafeDiscardStringContext (ournixLib.mkSystem {
              hostname = "radiance-test";
              platform = "x86_64-systemd-boot";
              machine = "asrock-x870-taichi";
              compute = [ "amd-vulkan" "amd-rocm-10-1" ];
              profile = "llm-inference-amd-radiance";
              diskLayout = "taichi-dualboot";
              diskDevices = { root = "/dev/vda"; };
              users.brian = { };
            }).config.system.build.toplevel.drvPath);
          eval-remix-plasma-nord = pkgs.writeText "eval-remix-plasma-nord"
            (builtins.unsafeDiscardStringContext (ournixLib.mkSystem {
              hostname = "remix-plasma-nord";
              platform = "x86_64-systemd-boot";
              profile = "workstation-dev";
              wm = "kwin";
              shell = "plasma-top-3col";
              theme = "nord-frost";
              diskLayout = "single-disk-btrfs";
              diskDevices = { root = "/dev/vda"; };
              users.brian = { };
            }).config.system.build.toplevel.drvPath);
          eval-remix-niri-catppuccin = pkgs.writeText "eval-remix-niri-catppuccin"
            (builtins.unsafeDiscardStringContext (ournixLib.mkSystem {
              hostname = "remix-niri-catppuccin";
              platform = "x86_64-systemd-boot";
              profile = "workstation-dev";
              art = "nord-niri-minimal";
              theme = "catppuccin-mocha";
              diskLayout = "single-disk-ext4";
              diskDevices = { root = "/dev/vda"; };
              users.brian = { };
            }).config.system.build.toplevel.drvPath);
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-linux") {
          eval-aarch64-e2e-vm = pkgs.writeText "eval-aarch64-e2e-vm"
            (builtins.unsafeDiscardStringContext self.nixosConfigurations.ournix-e2e-vm-aarch64.config.system.build.toplevel.drvPath);
          eval-apple-silicon = pkgs.writeText "eval-apple-silicon"
            (builtins.unsafeDiscardStringContext self.nixosConfigurations.apple-silicon-workstation.config.system.build.toplevel.drvPath);
        }
      );
    };
}
