#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM_DIR="${REPO_ROOT}/.vm"
DISK_IMG="${VM_DIR}/p1-vm.qcow2"
OVMF_CODE="/usr/share/edk2/x64/OVMF_CODE.4m.fd"
OVMF_VARS_SRC="/usr/share/edk2/x64/OVMF_VARS.4m.fd"
OVMF_VARS="${VM_DIR}/OVMF_VARS.4m.fd"

MODE="${1:-}"
shift || true

HEADLESS=false
ISO_PATH=""

for arg in "$@"; do
  case "$arg" in
    --headless) HEADLESS=true ;;
    *) ISO_PATH="$arg" ;;
  esac
done

mkdir -p "$VM_DIR"

if [[ ! -f "$OVMF_VARS" ]]; then
  cp "$OVMF_VARS_SRC" "$OVMF_VARS"
  chmod 0644 "$OVMF_VARS"
fi

if [[ ! -f "$DISK_IMG" ]]; then
  echo "Creating 40G QCOW2 disk at $DISK_IMG..."
  qemu-img create -f qcow2 "$DISK_IMG" 40G
fi

QEMU_ARGS=(
  -enable-kvm
  -machine q35,accel=kvm
  -cpu host
  -m 8192
  -smp 4
  -drive "if=pflash,format=raw,readonly=on,file=${OVMF_CODE}"
  -drive "if=pflash,format=raw,file=${OVMF_VARS}"
  -drive "file=${DISK_IMG},if=virtio,format=qcow2"
  -netdev "user,id=net0,hostfwd=tcp::2222-:22"
  -device virtio-net-pci,netdev=net0
  -device virtio-rng-pci
)

if [[ "$HEADLESS" == "true" ]]; then
  QEMU_ARGS+=(
    -nographic
    -serial mon:stdio
  )
else
  QEMU_ARGS+=(
    -device virtio-vga-gl
    -display gtk,gl=on
    -device qemu-xhci
    -device usb-tablet
  )
fi

case "$MODE" in
  iso)
    if [[ -z "$ISO_PATH" ]]; then
      ISO_PATH="$(find "${REPO_ROOT}/result/iso" -maxdepth 1 -name '*.iso' 2>/dev/null | head -n 1 || true)"
    fi
    if [[ -z "$ISO_PATH" || ! -f "$ISO_PATH" ]]; then
      echo "Error: ISO file not found. Build it first with: nix build .#iso" >&2
      exit 1
    fi
    echo "Booting ISO: $ISO_PATH (SSH forwarded on localhost:2222)"
    QEMU_ARGS+=(
      -cdrom "$ISO_PATH"
      -boot order=dc
    )
    ;;
  boot)
    echo "Booting installed VM disk: $DISK_IMG (SSH forwarded on localhost:2222)"
    ;;
  *)
    echo "Usage: $0 {iso [path/to.iso]|boot} [--headless]" >&2
    exit 1
    ;;
esac

exec qemu-system-x86_64 "${QEMU_ARGS[@]}"
