{
  meta = {
    kind = "machine";
    id = "thinkpad-p1-gen7";
    name = "Lenovo ThinkPad P1 Gen 7";
    description = "Intel Meteor Lake-P + NVIDIA RTX 3000 Ada hybrid workstation laptop with tuned power profiles, thinkfan, and eDP recovery.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "lenovo" "thinkpad" "laptop" "meteor-lake" "nvidia" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = false;
    match = {
      dmi = {
        sysVendor = "LENOVO";
        productNamePattern = "21KW*";
        boardNamePattern = null;
        chassisTypes = [ ];
      };
    };
    quirks = [
      "intel-wifi7-disable-be"
      "intel-btusb-no-autosuspend"
      "intel-i915-meteorlake-psr"
      "lid-no-wakeup"
      "nvidia-rtd3-laptop"
    ];
    recommendedCompute = [ "intel-vulkan" "nvidia-vulkan" ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "NVMe SSD"; }
    ];
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/hardware ];
    hardware.thinkpadP1.enable = lib.mkDefault true;
  };

  homeModule = { config, lib, ... }: {
    config = lib.mkIf (config.programs.plasma.enable or false) {
      programs.plasma = {
        shortcuts."services/edp-recover.desktop"."_launch" = "Display";
        configFile.kcminputrc."Libinput/11311/45/SNSL002D:00 2C2F:002D Touchpad" = {
          ClickMethod = "ClickMethodAreas";
          DisableWhileTyping = true;
          NaturalScroll = false;
          PointerAcceleration = "0.0";
          PointerAccelerationProfile = "Flat";
          TapAndDrag = false;
          TapToClick = false;
        };
      };
    };
  };
}
