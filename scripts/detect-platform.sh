#!/usr/bin/env bash
#
# Auto-detect the Ournix platform family from host hardware.
# Modeled after arches/scripts/detect-platform.sh.
#
# Detection logic:
#   1. uname -m -> x86_64 (amd64) or aarch64
#   2. On aarch64, detect Apple Silicon via device-tree (/sys/firmware/devicetree/base/compatible)
#      or SMBIOS DMI (/sys/class/dmi/id/sys_vendor == "Apple Inc.")
#      -> apple-silicon vs aarch64
#
# Override: set OURNIX_PLATFORM_FAMILY=amd64|aarch64|apple-silicon before sourcing.
#

if [[ -n "${OURNIX_PLATFORM_FAMILY:-}" ]]; then
  case "${OURNIX_PLATFORM_FAMILY}" in
    amd64|aarch64|apple-silicon) ;;
    *)
      echo "ERROR: Unknown OURNIX_PLATFORM_FAMILY='${OURNIX_PLATFORM_FAMILY}'" >&2
      echo "       Valid values: amd64, aarch64, apple-silicon" >&2
      return 1 2>/dev/null || exit 1
      ;;
  esac
else
  HOST_ARCH="$(uname -m)"
  case "${HOST_ARCH}" in
    x86_64)
      OURNIX_PLATFORM_FAMILY="amd64"
      ;;
    aarch64|arm64)
      if [[ -f /sys/firmware/devicetree/base/compatible ]] && \
         tr '\0' '\n' < /sys/firmware/devicetree/base/compatible | grep -q '^apple,'; then
        OURNIX_PLATFORM_FAMILY="apple-silicon"
      elif [[ -f /sys/class/dmi/id/sys_vendor ]] && \
           grep -qi '^Apple Inc\.' /sys/class/dmi/id/sys_vendor; then
        OURNIX_PLATFORM_FAMILY="apple-silicon"
      else
        OURNIX_PLATFORM_FAMILY="aarch64"
      fi
      ;;
    *)
      echo "ERROR: Unsupported host architecture '${HOST_ARCH}'" >&2
      echo "       Override with: OURNIX_PLATFORM_FAMILY=amd64|aarch64|apple-silicon" >&2
      return 1 2>/dev/null || exit 1
      ;;
  esac
fi

case "${OURNIX_PLATFORM_FAMILY}" in
  amd64)
    OURNIX_ARCH="x86_64"
    OURNIX_NIX_SYSTEM="x86_64-linux"
    OURNIX_VM_PLATFORM="x86_64-grub-vm"
    OURNIX_E2E_VM_ATTR="ournix-e2e-vm"
    OURNIX_QEMU_BIN="qemu-system-x86_64"
    if [[ -f /usr/share/edk2/x64/OVMF_CODE.4m.fd ]]; then
      OURNIX_OVMF_CODE="/usr/share/edk2/x64/OVMF_CODE.4m.fd"
      OURNIX_OVMF_VARS="/usr/share/edk2/x64/OVMF_VARS.4m.fd"
    else
      OURNIX_OVMF_CODE="/usr/share/edk2/ovmf/OVMF_CODE.fd"
      OURNIX_OVMF_VARS="/usr/share/edk2/ovmf/OVMF_VARS.fd"
    fi
    ;;
  aarch64|apple-silicon)
    OURNIX_ARCH="aarch64"
    OURNIX_NIX_SYSTEM="aarch64-linux"
    OURNIX_VM_PLATFORM="aarch64-grub-vm"
    OURNIX_E2E_VM_ATTR="ournix-e2e-vm-aarch64"
    OURNIX_QEMU_BIN="qemu-system-aarch64"
    OURNIX_OVMF_CODE="/usr/share/edk2/aarch64/QEMU_EFI-pflash.raw"
    OURNIX_OVMF_VARS="/usr/share/edk2/aarch64/vars-template-pflash.raw"
    ;;
esac

export OURNIX_PLATFORM_FAMILY OURNIX_ARCH OURNIX_NIX_SYSTEM \
       OURNIX_VM_PLATFORM OURNIX_E2E_VM_ATTR OURNIX_QEMU_BIN \
       OURNIX_OVMF_CODE OURNIX_OVMF_VARS

# If executed directly (not sourced), print detected values.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "OURNIX_PLATFORM_FAMILY=${OURNIX_PLATFORM_FAMILY}"
  echo "OURNIX_ARCH=${OURNIX_ARCH}"
  echo "OURNIX_NIX_SYSTEM=${OURNIX_NIX_SYSTEM}"
  echo "OURNIX_VM_PLATFORM=${OURNIX_VM_PLATFORM}"
  echo "OURNIX_QEMU_BIN=${OURNIX_QEMU_BIN}"
fi
