{
  meta = {
    kind = "quirk";
    id = "intel-btusb-no-autosuspend";
    name = "Intel BE200 Bluetooth Resume Fix";
    description = "Disables btusb USB autosuspend and restarts bluetoothd after suspend so audio stays connected on s2idle wake.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "intel" "bluetooth" "s2idle" "be200" "laptop" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "auto";
    rationale = "Intel BE200 Bluetooth (8087:0036) drops audio connections after s2idle resume when USB autosuspend is enabled.";
    match = {
      pciIds = [ ];
      pciVendor = null;
      usbIds = [ "8087:0036" ];
      cpuModelRegex = null;
      chassisTypes = [ ];
    };
  };

  nixosModule = { pkgs, ... }: {
    boot.extraModprobeConfig = ''
      # Prevent BE200 Bluetooth controller from dropping audio after s2idle resume
      options btusb enable_autosuspend=0
    '';

    systemd.services.bluetooth-resume-restart = {
      description = "Restart Bluetooth after waking up from suspend";
      after = [
        "suspend.target"
        "hibernate.target"
        "hybrid-sleep.target"
        "suspend-then-hibernate.target"
      ];
      wantedBy = [
        "suspend.target"
        "hibernate.target"
        "hybrid-sleep.target"
        "suspend-then-hibernate.target"
      ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.systemd}/bin/systemctl restart bluetooth.service";
      };
    };
  };
}
