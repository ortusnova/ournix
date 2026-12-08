{
  meta = {
    kind = "quirk";
    id = "apple-hid-pc-layout";
    name = "Apple Keyboard PC Layout (Swap Fn/Ctrl & Opt/Cmd)";
    description = "Configures hid_apple to swap Fn<->Left Ctrl and Option<->Command and default function keys to F1-F12 for a standard PC layout on Apple Silicon Macs.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "apple-silicon" "asahi" "keyboard" "hid_apple" "laptop" ];
    platforms = [ "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "opt-in";
    rationale = "Matches the Arches Apple Silicon hid_apple layout so Ctrl and Alt sit in standard PC positions across terminal and tiling shortcuts.";
    match = {
      pciIds = [ ];
      pciVendor = null;
      usbIds = [ ];
      cpuModelRegex = null;
      chassisTypes = [ ];
      dmiVendor = "Apple Inc.";
      deviceTreePrefix = "apple,";
    };
  };

  nixosModule = { ... }: {
    boot.extraModprobeConfig = ''
      options hid_apple swap_fn_leftctrl=1 swap_opt_cmd=1 fnmode=2
    '';
  };
}
