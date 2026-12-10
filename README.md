# Ournix — Modular Multi-Axis NixOS Distro Builder

Ournix turns NixOS into a modular, multi-axis system builder with **redistributable hardware quirks**, **use-case presets** (workstation & server), **shareable community Desktop Art Packs**, a **Rust + ratatui live installer wizard**, and a **SvelteKit + FastAPI + PostgreSQL web hub**.

## Architecture

Everything compiles around one catalog contract (`nix eval .#catalog --json`):

| Axis | Path | Responsibility |
|---|---|---|
| **Quirks** | [`catalog/quirks/`](catalog/quirks) | Device-class fixes (`amd-x3d`, `intel-wifi7-disable-be`, `nvidia-rtd3-laptop`, etc.) with PCI/USB/CPU/chassis match rules (`safety = "auto" \| "opt-in"`). Exported directly as `nixosModules.quirks.<id>`. |
| **Machines** | [`catalog/machines/`](catalog/machines) | DMI & device-tree matched hardware stacks (`thinkpad-p1-gen7`, `asrock-x870-taichi`, `apple-silicon-mac`, `vm`, `generic-laptop`, `generic-desktop`). |
| **Platforms** | [`catalog/platforms/`](catalog/platforms) | Multi-arch platform families delineating **amd64** (`x86_64-systemd-boot`, `x86_64-limine`, `x86_64-grub-vm`), **aarch64** (`aarch64-systemd-boot`, `aarch64-grub-vm`), and **apple-silicon** (`apple-silicon`, Asahi `m1n1 -> U-Boot` chain with destructive auto-wipe disabled). |
| **Compute** | [`catalog/compute/`](catalog/compute) | Vendor × API GPU stacks (`amd-vulkan`, `amd-rocm`, `apple-asahi-vulkan`, `intel-vulkan`, `nvidia-vulkan`, `nvidia-cuda`) with `cachePolicy` badges. |
| **Modules** | [`catalog/modules/`](catalog/modules) | Granular system capabilities (`core`, `dev-tools`, `dev-toolchains`, `dev-services`, `containers`, `recovery-tools`, `server-base`, `server-inference`, `homelab-*`). |
| **Profiles** | [`catalog/profiles/`](catalog/profiles) | Curated use-cases (`workstation-dev`, `headless-server`, `llm-inference`) with SSH/firewall posture. |
| **Window Managers** | [`catalog/wms/`](catalog/wms) | Display server & Wayland/KDE compositors (`kwin`, `kwin-arches-patched`, `niri`, `hyprland`, `none`). |
| **Desktop Shells** | [`catalog/shells/`](catalog/shells) | Widget layouts, bars, launchers, tiling geometry & keybinds (`plasma-top-3col`, `plasma-minimal`, `waybar-fuzzel-mako`, `terminal-tmux-zsh`) declaring `compatibleWms` and reading `config.ournix.theme`. |
| **Visual Themes** | [`catalog/themes/`](catalog/themes) | WM- & shell-agnostic semantic palettes, polarity, fonts, icons & cursors (`arches-breeze`, `midnight-breeze`, `nord-frost`, `catppuccin-mocha`, `gruvbox-dark`) + safe JSON **Tier-1 Community Themes** ([`lib/tier1-theme.nix`](lib/tier1-theme.nix)). |
| **Desktop Art** | [`catalog/art/`](catalog/art) | Named showcase compositions (`WM × Shell/Layout × Visual Theme`) such as `arches-breeze-3col`, `midnight-plasma`, `nord-niri-minimal`, `catppuccin-hyprland`, and `minimal-terminal`, installable as-is or remixed layer-by-layer. |
| **Disk Layouts** | [`catalog/disk-layouts/`](catalog/disk-layouts) | Parameterized `disko` layouts (`single-disk-ext4`, `single-disk-btrfs`, `llm-workstation`, `taichi-dualboot`) using natural-language disk role descriptors. |

### Composable Desktop Art

Every desktop environment look is decomposed into three orthogonal layers (`lib/theme-module.nix` defines `ournix.theme`):

```nix
ournix.lib.mkSystem {
  hostname = "workstation";
  platform = "x86_64-systemd-boot";
  profile  = "workstation-dev";
  # Mix any WM + compatible Shell + any Author's Visual Theme:
  wm    = "kwin";            # or "niri", "hyprland", "none"
  shell = "plasma-top-3col"; # or "waybar-fuzzel-mako" (for niri/hyprland)
  theme = "nord-frost";      # stacks identically onto Plasma, Niri, or Hyprland
}
```

Power users and existing hosts compose systems cleanly via [`lib.mkSystem`](lib/default.nix) (see `p1-vm` and `taichi` in [`flake.nix`](flake.nix)), while curious users download **one Generic Live ISO** (`nix build .#generic-iso`), enter a 6-character Blueprint short code from the Web UI (or compose locally in the Rust TUI), let `ournix` auto-match their hardware and disks, and stream binaries straight from the binary cache.

---

## Repository Components

- **Core Flake & Catalog:** [`flake.nix`](flake.nix), [`lib/`](lib), [`catalog/`](catalog)
- **Rust + Ratatui Wizard (`ournix`):** [`wizard/`](wizard) + [`pkgs/ournix-wizard.nix`](pkgs/ournix-wizard.nix)
  - `ournix wizard` — interactive 7-screen Ratatui installer
  - `ournix scan [--json]` — live PCI/USB/DMI/CPU hardware matcher
  - `ournix generate` / `ournix install` — generates `/mnt/etc/nixos/flake.nix` and drives `disko` + `nixos-install`
  - `ournix rescan` — diffs live hardware against `/etc/ournix/manifest.json`
- **Web Backend (FastAPI + SQLAlchemy + PostgreSQL):** [`web/backend/`](web/backend)
- **Web Frontend (TypeScript + SvelteKit):** [`web/frontend/`](web/frontend)
- **Homelab Deployment (Talos K8s + Attic + Forgejo CI):** [`deploy/homelab/`](deploy/homelab)

---

## Quickstart: Local Prototype Stack & Automated QEMU E2E Proof

1. **Populate the signed local binary cache & build the E2E Generic ISO:**
   ```bash
   ./scripts/dev-stack.sh init-cache
   ```
2. **Start the local prototype stack** (PostgreSQL on `:5433`, signed HTTP Nix cache on `:8085`, FastAPI on `:8000`, SvelteKit on `:3000`):
   ```bash
   ./scripts/dev-stack.sh start
   ```
   Open `http://127.0.0.1:3000` to browse Desktop Art, Hardware Quirks, and compose a Blueprint.
3. **Run the full automated QEMU/KVM E2E install proof** (creates a Blueprint via Web API, boots the Generic ISO, runs `ournix scan`, installs exclusively from `http://10.0.2.2:8085`, reboots into the installed QCOW2 disk, and verifies `hostname`, `/etc/ournix/manifest.json`, and active services over SSH):
   ```bash
   ./scripts/e2e-qemu-test.sh
   ```

---

## Tests & Validation

```bash
# NixOS catalog, conflict assertions, and host evaluations
nix flake check

# Rust wizard, hardware matching, disk role resolver, and ratatui tests
(cd wizard && cargo test)

# FastAPI + PostgreSQL API integration tests
./scripts/pg-local.sh start
(cd web/backend && uv run pytest -v)
./scripts/pg-local.sh stop

# TypeScript + SvelteKit typecheck & production build
(cd web/frontend && npm run check && npm run build)
```

---

## Existing Hardware Targets (ThinkPad P1 Gen 7 & Taichi Server)

- **ThinkPad P1 Gen 7 ISO & QEMU VM:**
  ```bash
  nix build .#iso
  ./scripts/vm-test.sh iso
  ```
- **Taichi Headless Server & Installer ISO:**
  ```bash
  nix build .#taichi-iso -o result-taichi-iso
  ```
  See [`hosts/taichi-iso/default.nix`](hosts/taichi-iso/default.nix) for the guarded `sudo install-taichi` workflow targeting the Samsung 9100 PRO with dual-boot Talos partition slots.

---

## License

Ournix is licensed under the **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)**. See [`LICENSE`](LICENSE) for the full text.

