#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/detect-platform.sh
source "${REPO_ROOT}/scripts/detect-platform.sh"

VM_DIR="${REPO_ROOT}/.vm"
DISK_IMG="${VM_DIR}/ournix-vm-${OURNIX_ARCH}.qcow2"
OVMF_CODE="${OURNIX_OVMF_CODE}"
OVMF_VARS_SRC="${OURNIX_OVMF_VARS}"
OVMF_VARS="${VM_DIR}/OVMF_VARS-${OURNIX_ARCH}.fd"
VM_MEM="${OURNIX_VM_MEM:-4096}"
VM_SMP="${OURNIX_VM_SMP:-4}"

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

if [[ "${OURNIX_ARCH}" == "aarch64" ]]; then
  QEMU_ARGS=(
    -M virt,accel=kvm
    -enable-kvm
    -cpu host
    -m "${VM_MEM}"
    -smp "${VM_SMP}"
    -drive "if=pflash,format=raw,readonly=on,file=${OVMF_CODE}"
    -drive "if=pflash,format=raw,file=${OVMF_VARS}"
    -drive "file=${DISK_IMG},if=virtio,format=qcow2"
    -netdev "user,id=net0,hostfwd=tcp::2222-:22"
    -device virtio-net-pci,netdev=net0
    -device virtio-rng-pci
  )
else
  QEMU_ARGS=(
    -enable-kvm
    -machine q35,accel=kvm
    -cpu host
    -m "${VM_MEM}"
    -smp "${VM_SMP}"
    -drive "if=pflash,format=raw,readonly=on,file=${OVMF_CODE}"
    -drive "if=pflash,format=raw,file=${OVMF_VARS}"
    -drive "file=${DISK_IMG},if=virtio,format=qcow2"
    -netdev "user,id=net0,hostfwd=tcp::2222-:22"
    -device virtio-net-pci,netdev=net0
    -device virtio-rng-pci
  )
fi

if [[ "$HEADLESS" == "true" ]]; then
  QEMU_ARGS+=(
    -nographic
    -serial mon:stdio
  )
else
  if [[ "${OURNIX_ARCH}" == "aarch64" ]]; then
    QEMU_ARGS+=(
      -device virtio-gpu-pci
      -device qemu-xhci
      -device usb-kbd
      -device usb-tablet
    )
  else
    QEMU_ARGS+=(
      -device virtio-vga-gl
      -display gtk,gl=on
      -device qemu-xhci
      -device usb-tablet
    )
  fi
fi

case "$MODE" in
  iso)
    if [[ -z "$ISO_PATH" ]]; then
      ISO_PATH="$(find "${REPO_ROOT}/result/iso" -maxdepth 1 -name '*.iso' 2>/dev/null | head -n 1 || true)"
    fi
    if [[ -z "$ISO_PATH" || ! -f "$ISO_PATH" ]]; then
      echo "Error: ISO file not found. Build it first with: nix build .#packages.${OURNIX_NIX_SYSTEM}.generic-iso" >&2
      exit 1
    fi
    echo "Booting ${OURNIX_ARCH} ISO: $ISO_PATH (SSH forwarded on localhost:2222)"
    if [[ "${OURNIX_ARCH}" == "aarch64" ]]; then
      QEMU_ARGS+=(
        -device qemu-xhci
        -device usb-storage,drive=cdrom0,bootindex=1
        -drive "id=cdrom0,file=${ISO_PATH},format=raw,if=none,media=cdrom,readonly=on"
      )
    else
      QEMU_ARGS+=(
        -cdrom "$ISO_PATH"
        -boot order=dc
      )
    fi
    ;;
  boot)
    echo "Booting installed ${OURNIX_ARCH} VM disk: $DISK_IMG (SSH forwarded on localhost:2222)"
    ;;
  *)
    echo "Usage: $0 {iso [path/to.iso]|boot} [--headless]" >&2
    exit 1
    ;;
esac

exec "${OURNIX_QEMU_BIN}" "${QEMU_ARGS[@]}"
