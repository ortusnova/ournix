{
  meta = {
    kind = "quirk";
    id = "intel-i915-meteorlake-psr";
    name = "Intel Meteor Lake eDP PSR / DC Wake Fix";
    description = "Disables i915 Panel Self Refresh, Panel Replay, and DC5/DC6 gating to prevent black internal display after lid-open/resume.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "intel" "i915" "display" "meteor-lake" "laptop" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "opt-in";
    rationale = "Prevents DDI BUF A timeout and PSR wedge on Meteor Lake eDP panels at a cost of ~1W idle power.";
    match = {
      pciIds = [ "8086:7d55" "8086:7dd5" ];
      pciVendor = null;
      usbIds = [ ];
      cpuModelRegex = null;
      chassisTypes = [ 8 9 10 11 14 ];
    };
  };

  nixosModule = { ... }: {
    boot.extraModprobeConfig = ''
      # Prevent Meteor Lake eDP PSR/DC5/DC6 resume black-screen races
      options i915 enable_psr=0 enable_panel_replay=0 enable_dc=0
    '';
  };
}
