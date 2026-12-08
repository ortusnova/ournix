{ self
, nixpkgs
, home-manager
, plasma-manager
, disko
, kde-kwin
, kde-task-manager
, radiance
, homelab
}:

let
  lib = nixpkgs.lib;
  tier1 = import ./tier1-art.nix { inherit lib; };
  cat = import ./catalog.nix {
    inherit lib;
    tier1Allowlist = tier1.tier1Allowlist;
  };
  units = cat.units;

  lookupUnit = category: name:
    if builtins.hasAttr name units.${category}
    then units.${category}.${name}
    else throw "Ournix: unknown ${category} '${name}'. Available: ${lib.concatStringsSep ", " (builtins.attrNames units.${category})}";

  # Resolve a user's configuration into a NixOS user + optional Home Manager entry
  mkUserNixosConfig = username: userSpec: pkgs: {
    isNormalUser = true;
    shell = pkgs.zsh;
    linger = userSpec.linger or false;
    initialPassword = userSpec.initialPassword or "changeme";
    extraGroups = userSpec.extraGroups or [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "kvm"
      "podman"
    ];
    openssh.authorizedKeys.keys = userSpec.sshKeys or [ ];
  } // (lib.optionalAttrs (userSpec ? subUidRanges) { inherit (userSpec) subUidRanges; })
    // (lib.optionalAttrs (userSpec ? subGidRanges) { inherit (userSpec) subGidRanges; });

  mkSystem =
    { system ? null
    , hostname
    , platform ? "x86_64-systemd-boot"
    , machine ? null
    , quirks ? [ ]
    , compute ? [ ]
    , profile ? "headless-server"
    , art ? null
    , tier1Art ? null
    , modules ? [ ]
    , diskLayout ? null
    , diskDevices ? { }
    , users ? { }
    , extraNixosModules ? [ ]
    , extraHomeModules ? [ ]
    }:
    let
      platformUnit = lookupUnit "platforms" platform;
      resolvedSystem =
        if system != null then system
        else (platformUnit.meta.system or "x86_64-linux");
      platformFamily =
        platformUnit.meta.family or (if resolvedSystem == "aarch64-linux" then "aarch64" else "amd64");
      machineUnit = if machine != null then lookupUnit "machines" machine else null;
      profileUnit = if profile != null then lookupUnit "profiles" profile else null;

      artUnit =
        if tier1Art != null then tier1.tier1ArtToModules tier1Art
        else if art != null then lookupUnit "art" art
        else if profileUnit != null && (profileUnit.meta.defaultArt or null) != null then
          lookupUnit "art" profileUnit.meta.defaultArt
        else null;

      machineQuirkIds = if machineUnit != null then (machineUnit.meta.quirks or [ ]) else [ ];
      allQuirkIds = lib.unique (machineQuirkIds ++ quirks);
      quirkUnits = map (lookupUnit "quirks") allQuirkIds;

      computeUnits = map (lookupUnit "compute") (lib.unique compute);

      profileModuleIds = if profileUnit != null then (profileUnit.meta.modules or [ ]) else [ "core" ];
      allModuleIds = lib.unique ([ "core" ] ++ profileModuleIds ++ modules);
      moduleUnits = map (lookupUnit "modules") allModuleIds;

      diskLayoutUnit = if diskLayout != null then lookupUnit "diskLayouts" diskLayout else null;

      selectedUnits =
        [ platformUnit ]
        ++ lib.optional (machineUnit != null) machineUnit
        ++ quirkUnits
        ++ computeUnits
        ++ lib.optional (profileUnit != null) profileUnit
        ++ lib.optional (artUnit != null) artUnit
        ++ moduleUnits
        ++ lib.optional (diskLayoutUnit != null) diskLayoutUnit;

      selectedIds = map (u: u.meta.id) selectedUnits;

      # Validate requires, conflicts & target platform/system compatibility at Nix evaluation time
      missingReqs = lib.concatMap (u:
        let reqs = u.meta.requires or [ ];
        in map (r: "${u.meta.id} requires '${r}'") (builtins.filter (r: !(builtins.elem r selectedIds)) reqs)
      ) selectedUnits;

      conflictMsgs = lib.concatMap (u:
        let confs = u.meta.conflicts or [ ];
        in map (c: "${u.meta.id} conflicts with '${c}'") (builtins.filter (c: builtins.elem c selectedIds) confs)
      ) selectedUnits;

      platformMismatchMsgs =
        lib.optional
          ((platformUnit.meta ? system) && platformUnit.meta.system != resolvedSystem)
          "platform '${platformUnit.meta.id}' requires system '${platformUnit.meta.system}', got '${resolvedSystem}'"
        ++ lib.concatMap (u:
          let supported = u.meta.platforms or [ ];
          in lib.optional
            (supported != [ ] && !(builtins.elem resolvedSystem supported))
            "'${u.meta.id}' does not support system '${resolvedSystem}' (supported: ${lib.concatStringsSep ", " supported})"
        ) selectedUnits;

      desktopArts = builtins.filter (u: (u.meta.desktop or "none") != "none")
        (lib.optional (artUnit != null) artUnit);

      manifest = {
        system = resolvedSystem;
        inherit hostname platform platformFamily machine profile;
        quirks = allQuirkIds;
        compute = lib.unique compute;
        modules = allModuleIds;
        art = if artUnit != null then artUnit.meta.id else null;
        tier1Art = if tier1Art != null then tier1Art.id or "custom" else null;
        diskLayout = diskLayout;
      };

      unitNixosModules =
        lib.concatMap (u: lib.optional (u ? nixosModule) u.nixosModule) selectedUnits;

      unitHomeModules =
        lib.concatMap (u: lib.optional (u ? homeModule) u.homeModule) selectedUnits;

      diskoModules =
        if diskLayoutUnit != null then
          [
            disko.nixosModules.disko
            (diskLayoutUnit.diskoFn { disks = diskDevices; })
          ]
        else [ ];

      specialArgs = {
        inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager radiance homelab;
      };

      baseConfigModule = { pkgs, ... }: {
        networking.hostName = hostname;

        environment.etc."ournix/manifest.json".text = builtins.toJSON manifest;

        users.users = lib.mapAttrs (uname: uspec: mkUserNixosConfig uname uspec pkgs) users;

        home-manager = lib.mkIf (users != { }) {
          useGlobalPkgs = true;
          useUserPackages = true;
          extraSpecialArgs = { inherit plasma-manager; };
          users = lib.mapAttrs (uname: uspec: { ... }: {
            imports =
              [ ../home/shell.nix ]
              ++ unitHomeModules
              ++ (uspec.extraHomeModules or [ ])
              ++ extraHomeModules;
            home.stateVersion = "26.11";
            programs.home-manager.enable = true;
          }) users;
        };
      };
    in
    assert lib.assertMsg (missingReqs == [ ])
      "Ournix dependency error on host '${hostname}': ${lib.concatStringsSep "; " missingReqs}";
    assert lib.assertMsg (conflictMsgs == [ ])
      "Ournix conflict error on host '${hostname}': ${lib.concatStringsSep "; " conflictMsgs}";
    assert lib.assertMsg (platformMismatchMsgs == [ ])
      "Ournix platform compatibility error on host '${hostname}': ${lib.concatStringsSep "; " platformMismatchMsgs}";
    assert lib.assertMsg (builtins.length desktopArts <= 1)
      "Ournix allows at most one graphical desktop art pack per system";
    lib.nixosSystem {
      system = resolvedSystem;
      inherit specialArgs;
      modules =
        [ baseConfigModule ]
        ++ lib.optional (users != { }) home-manager.nixosModules.home-manager
        ++ unitNixosModules
        ++ diskoModules
        ++ extraNixosModules;
    };

  mkGenericIso =
    { system ? "x86_64-linux"
    , hostname ? "ournix-iso"
    , volumeID ? "OURNIX_2611"
    , extraSubstituters ? [ ]
    , extraTrustedPublicKeys ? [ ]
    , wizardPkg
    , catalogJsonPkg
    , sshAuthorizedKeys ? [ ]
    , apiUrl ? "http://10.0.2.2:8000"
    }:
    let
      specialArgs = {
        inherit self nixpkgs home-manager plasma-manager disko kde-kwin kde-task-manager radiance homelab;
      };
    in
    lib.nixosSystem {
      inherit system specialArgs;
      modules = [
        ({ modulesPath, lib, pkgs, ... }: {
          imports = [
            "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
            ../modules/core
            home-manager.nixosModules.home-manager
          ];

          networking.hostName = hostname;
          boot.supportedFilesystems.zfs = lib.mkForce false;
          hardware.enableRedistributableFirmware = true;

          boot.kernelParams = [
            (if system == "aarch64-linux" then "console=ttyAMA0,115200n8" else "console=ttyS0,115200n8")
            "console=tty0"
          ];

          nix.settings = {
            extra-substituters = extraSubstituters;
            extra-trusted-public-keys = extraTrustedPublicKeys;
          };

          services.openssh = {
            enable = true;
            settings = {
              PasswordAuthentication = false;
              KbdInteractiveAuthentication = false;
              PermitRootLogin = "prohibit-password";
            };
          };

          users.users.nixos = {
            shell = pkgs.zsh;
            extraGroups = [ "wheel" "video" "render" "kvm" ];
            openssh.authorizedKeys.keys = sshAuthorizedKeys;
          };
          users.users.root.openssh.authorizedKeys.keys = sshAuthorizedKeys;

          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            users.nixos = import ../home/server.nix;
          };

          environment.etc."ournix/flake".source = self;
          environment.etc."ournix/catalog.json".source = catalogJsonPkg;
          environment.etc."ournix/api-url".text = apiUrl;

          environment.systemPackages = [
            wizardPkg
            pkgs.disko
            pkgs.nixos-install-tools
            pkgs.pciutils
            pkgs.usbutils
            pkgs.dmidecode
            pkgs.util-linux
            pkgs.gptfdisk
            pkgs.parted
            pkgs.btrfs-progs
            pkgs.xfsprogs
            pkgs.e2fsprogs
            pkgs.dosfstools
            pkgs.jq
            pkgs.curl
            pkgs.git
          ];

          isoImage = {
            squashfsCompression = "lz4";
            forceTextMode = true;
            inherit volumeID;
            storeContents = [
              self.outPath
              nixpkgs.outPath
              home-manager.outPath
              plasma-manager.outPath
              disko.outPath
            ] ++ lib.optionals (system == "x86_64-linux") [
              kde-kwin.outPath
              kde-task-manager.outPath
              radiance.outPath
              homelab.outPath
            ];
          };
        })
      ];
    };
in
{
  inherit
    mkSystem
    mkGenericIso
    units
    ;
  inherit (cat)
    catalogData
    nixosModules
    homeModules
    diskoLayouts
    ;
  inherit (tier1)
    tier1Allowlist
    tier1ArtToModules
    ;
}
