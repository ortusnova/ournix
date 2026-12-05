{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.thinkpadP1;
in
{
  config = lib.mkIf cfg.enable {
    hardware.cpu.intel.updateMicrocode = true;

    # Intel Arc (Meteor Lake-P) daily driver graphics + VA-API / QSV
    hardware.graphics = {
      enable = true;
      extraPackages = with pkgs; [
        intel-media-driver
        vpl-gpu-rt
      ];
    };

    # Kernel module quirks for ThinkPad P1 Gen 7 (Meteor Lake + Intel BE200)
    boot.extraModprobeConfig = ''
      # Prevent Meteor Lake eDP PSR/DC5/DC6 resume black-screen races
      options i915 enable_psr=0 enable_panel_replay=0 enable_dc=0

      # Disable 802.11be on Intel BE200 Wi-Fi 7 (8086:272b) to prevent firmware crash loops
      options iwlwifi disable_11be=1

      # Prevent BE200 Bluetooth controller from dropping audio after s2idle resume
      options btusb enable_autosuspend=0
    '';

    # Optional DisplayLink support (requires manual displaylink-630.zip prefetch)
    boot.extraModulePackages = lib.optionals cfg.displaylink.enable [
      config.boot.kernelPackages.evdi
    ];
    services.xserver.videoDrivers = lib.mkIf cfg.displaylink.enable [ "displaylink" ];

    services.udev.extraRules = ''
      # Meteor Lake uses s2idle (no ACPI S3); prevent PNP0C0D lid transitions from waking the machine
      SUBSYSTEM=="platform", KERNEL=="PNP0C0D:*", ATTR{power/wakeup}="disabled"

      # EDL USB device permissions (Qualcomm, Sony, LG, Sierra, ZTE, SIMCOM)
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="05c6", ATTRS{idProduct}=="9008", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0fce", ATTRS{idProduct}=="9dde", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0fce", ATTRS{idProduct}=="ade3", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0fce", ATTRS{idProduct}=="ade5", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0fce", ATTRS{idProduct}=="aded", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="05c6", ATTRS{idProduct}=="9006", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="05c6", ATTRS{idProduct}=="900e", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="1004", ATTRS{idProduct}=="61a1", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="1199", ATTRS{idProduct}=="9071", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="19d2", ATTRS{idProduct}=="0076", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="1e0e", ATTRS{idProduct}=="9001", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="1e0e", ATTRS{idProduct}=="9008", TAG+="uaccess"
    '';

    # Restart bluetoothd after resume so BE200 audio reconnects reliably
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
