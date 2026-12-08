{
  meta = {
    kind = "quirk";
    id = "lid-no-wakeup";
    name = "Disable ACPI Lid Wakeup (s2idle Laptops)";
    description = "Prevents PNP0C0D ACPI lid transitions from firing wake events on s2idle laptops that wake immediately when closed.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "acpi" "lid" "s2idle" "suspend" "laptop" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "opt-in";
    rationale = "On s2idle-only laptops where PNP0C0D fires on lid close as well as open, closing the lid after suspend wakes the machine back up.";
    match = {
      pciIds = [ ];
      pciVendor = null;
      usbIds = [ ];
      cpuModelRegex = null;
      chassisTypes = [ 8 9 10 11 14 ];
    };
  };

  nixosModule = { ... }: {
    services.udev.extraRules = ''
      # Prevent PNP0C0D ACPI lid transitions from waking s2idle machines
      SUBSYSTEM=="platform", KERNEL=="PNP0C0D:*", ATTR{power/wakeup}="disabled"
    '';
  };
}
