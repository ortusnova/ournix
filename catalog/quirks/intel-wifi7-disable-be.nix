{
  meta = {
    kind = "quirk";
    id = "intel-wifi7-disable-be";
    name = "Intel Wi-Fi 7 (BE200/BE201) Stability Fix";
    description = "Disables 802.11be (Wi-Fi 7) in iwlwifi to prevent firmware crash loops and PCIe bus stalls on BE200/BE201.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "intel" "wifi" "iwlwifi" "be200" "stability" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "auto";
    rationale = "Intel BE200/BE201 firmware 802.11be paths can crash repeatedly, triggering synchronous PCIe resets that stall Wayland compositors.";
    match = {
      pciIds = [ "8086:272b" "8086:272e" ];
      pciVendor = null;
      usbIds = [ ];
      cpuModelRegex = null;
      chassisTypes = [ ];
    };
  };

  nixosModule = { ... }: {
    boot.extraModprobeConfig = ''
      # Disable 802.11be on Intel BE200/BE201 Wi-Fi 7 to prevent firmware crash loops
      options iwlwifi disable_11be=1
    '';
  };
}
