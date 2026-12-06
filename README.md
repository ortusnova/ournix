# NixOS 26.11 ("Zokor") — ThinkPad P1 Gen 7 & Taichi Server

Declarative NixOS 26.11 Flake producing:

- **`p1-iso` / `p1-vm`** — KDE Plasma 6.8 live/installer ISO and VM install target for the Lenovo ThinkPad P1 Gen 7 (`21KWS3UJ00`, Meteor Lake + RTX 3000 Ada), running Linux 7.3 with custom `kde-kwin` and `kde-task-manager` patches.
- **`taichi` / `taichi-iso`** — Headless inference & build server target and offline SSH-accessible installer ISO for the ASRock X870 Taichi Creator (`9950X3D` + Radeon AI PRO R9700 `gfx1201`), targeting the Samsung SSD 9100 PRO 2TB with dual-boot NixOS + Talos Linux support.

## ThinkPad P1 Gen 7 Quickstart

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

## Taichi Headless Server Quickstart

### Build the Installer ISO

```bash
nix build .#taichi-iso -o result-taichi-iso
```

Flash `result-taichi-iso/iso/nixos-26.11.*-x86_64-linux.iso` to a USB drive:

```bash
sudo dd if=result-taichi-iso/iso/nixos-26.11.*-x86_64-linux.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

### Headless SSH Install onto Samsung SSD 9100 PRO

1. Boot `taichi` from the USB ISO (SSH is enabled with `brian`'s `ed25519` keys on `nixos@nixos-taichi-iso.local` and `root@nixos-taichi-iso.local`).
2. Back up or migrate any needed data off `/mnt/nvme` (`lindroid/`, `marketstore/`, `models/`) before wiping the Samsung 9100 PRO (`S7YCNJ0YB19321Z`).
3. Run the guarded offline installer (creates `4G EFI` + `100G btrfs /` + `100G Talos (META/STATE/EPHEMERAL)` + remainder `xfs /home`, leaving WD SN850X and the 8TB SATA drive untouched):

```bash
sudo install-taichi
```

### Post-Install Setup & Dual-Boot Notes

- **User setup:** Default login user is `brian` (key-only SSH enabled; set local `sudo` password with `sudo passwd brian`).
- **vLLM (ROCm 10.0, `gfx1201`):** Run `taichi-vllm-setup` as `brian` to populate `~/opt/vllm/runtime` with the pinned ROCm 10.0 Python 3.14 wheel (backed by `programs.nix-ld`).
- **Inference engines:** `radiance` (also at `/opt/radiance`), `llama-swap`, `llama-cpp-vulkan` (default on `PATH`), and `llama-cpp-rocm` (`/opt/llama.cpp-rocm` and `llama-*-rocm` wrappers) are pre-installed, alongside `/opt/rocm` and non-destructive mounting of `LABEL=models` at `/opt/models`.
- **Talos Linux dual-boot (Option A):** Do **not** run `talos.install.disk` against the whole drive (that would wipe NixOS and `/home`). Copy the Talos UKI (`.efi`) into the shared 4 GiB `EFI` partition (`/boot/EFI/Linux/`) and add a `systemd-boot` loader entry; Talos will discover the pre-carved `META` (1 MiB), `STATE` (100 MiB), and `EPHEMERAL` (~99.9 GiB) GPT partition labels automatically.
