# NixOS 26.11 ("Zokor") — ThinkPad P1 Gen 7

Declarative NixOS 26.11 Flake for the Lenovo ThinkPad P1 Gen 7 (`21KWS3UJ00`, Meteor Lake + RTX 3000 Ada), producing:

- **`p1-iso`** — Bootable KDE Plasma 6.8 live/installer ISO running Linux 7.3 with the full workstation toolchain, Home Manager + `plasma-manager` desktop customizations, and the ThinkPad P1 Gen 7 hardware/power stack (degrading gracefully in VMs).
- **`p1-vm`** — QEMU/KVM VM install target using UEFI GRUB2 + `ext4` via `disko`, sharing the exact same core, desktop, workstation, and user modules.

## Quickstart

### Build the ISO & VM Config

```bash
nix flake check
nix build .#iso
```

The built ISO is written to `result/iso/nixos-*.iso`.

### Test & Install in QEMU

Boot the live ISO in QEMU (OVMF UEFI + KVM + `virtio-vga-gl`, SSH forwarded on `localhost:2222`):

```bash
./scripts/vm-test.sh iso
```

Inside the live ISO, install `p1-vm` offline onto `/dev/vda` (`disko` GPT + 512 MiB ESP + ext4 + GRUB2):

```bash
sudo install-p1-vm
```

Then power off and boot the installed VM disk:

```bash
./scripts/vm-test.sh boot
```

Default VM login user is `brian` with initial password `changeme` (change immediately after first login).

## Optional Hardware Toggles

- **Unfree CUDA (`hardware.thinkpadP1.cuda.enable`):** Defaults to `false` for fast binary-cached ISO builds (uses `ollama-vulkan` + `llama-cpp`, while keeping `nvidia-open`, PRIME offload, RTD3, and `nvidia-smi` enabled). Set to `true` on bare-metal P1 or when using a CUDA binary cache to switch to `ollama-cuda`, `llama-cpp-cuda`, and `cudaPackages.cudatoolkit`.
- **DisplayLink (`hardware.thinkpadP1.displaylink.enable`):** Defaults to `false` because `pkgs.displaylink` in nixpkgs uses `requireFile` (`displaylink-630.zip`).

## Custom KDE Patches

`overlays/kde-patches.nix` applies the patches from `~/dev/kde-kwin` and `~/dev/kde-task-manager` via `kdePackages.overrideScope` with zero fuzz (`-F0`) on top of NixOS 26.11's `kwin` and `plasma-desktop` (`6.8.4`). To pick up new commits from those repos:

```bash
nix flake update kde-kwin kde-task-manager
```
