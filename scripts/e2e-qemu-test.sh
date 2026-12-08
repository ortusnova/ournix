#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/detect-platform.sh
source "${REPO_ROOT}/scripts/detect-platform.sh"

if [[ "${OURNIX_PLATFORM_FAMILY}" == "apple-silicon" ]]; then
  echo "==> Apple Silicon host detected — targeting aarch64 QEMU/KVM virt VM (${OURNIX_VM_PLATFORM})"
fi

E2E_DIR="${REPO_ROOT}/.e2e"
DISK_IMG="${E2E_DIR}/e2e-target-${OURNIX_ARCH}.qcow2"
OVMF_CODE="${OURNIX_OVMF_CODE}"
OVMF_VARS_SRC="${OURNIX_OVMF_VARS}"
OVMF_VARS="${E2E_DIR}/OVMF_VARS-${OURNIX_ARCH}.fd"
SSH_KEY="${E2E_DIR}/id_ed25519"
SSH_PUB="${REPO_ROOT}/scripts/e2e-test-key.pub"
ISO_PATH="${REPO_ROOT}/.local-cache/isos/ournix-e2e-${OURNIX_ARCH}.iso"
if [[ ! -f "${ISO_PATH}" ]]; then
  ISO_PATH="${REPO_ROOT}/.local-cache/isos/ournix-e2e.iso"
fi
CACHE_PUB="${REPO_ROOT}/.local-cache/keys/ournix-local-1.pub"
VM_MEM="${OURNIX_VM_MEM:-4096}"
VM_SMP="${OURNIX_VM_SMP:-4}"

QEMU_PID=""

cleanup() {
  if [[ -n "${QEMU_PID}" ]] && kill -0 "${QEMU_PID}" 2>/dev/null; then
    kill "${QEMU_PID}" 2>/dev/null || true
    wait "${QEMU_PID}" 2>/dev/null || true
  fi
  "${REPO_ROOT}/scripts/dev-stack.sh" stop >/dev/null 2>&1 || true
}
trap cleanup EXIT

if [[ "${OURNIX_QEMU_DRY_RUN:-0}" == "1" ]]; then
  echo "DRY-RUN: platform=${OURNIX_PLATFORM_FAMILY} arch=${OURNIX_ARCH} vm_platform=${OURNIX_VM_PLATFORM} qemu=${OURNIX_QEMU_BIN} mem=${VM_MEM}M ovmf=${OVMF_CODE}"
  exit 0
fi

if [[ ! -f "${ISO_PATH}" ]]; then
  echo "Error: ${ISO_PATH} not found. Run ./scripts/dev-stack.sh init-cache first." >&2
  exit 1
fi
if [[ ! -f "${CACHE_PUB}" ]]; then
  echo "Error: ${CACHE_PUB} not found. Run ./scripts/dev-stack.sh init-cache first." >&2
  exit 1
fi

chmod 0600 "${SSH_KEY}"

echo "==> 1. Starting Ournix prototype stack (Postgres, Binary Cache, FastAPI, SvelteKit)..."
"${REPO_ROOT}/scripts/dev-stack.sh" start

echo "==> 2. Creating E2E Blueprint via Web API..."
BP_JSON="$(curl -sf -X POST http://127.0.0.1:8000/api/blueprints \
  -H 'content-type: application/json' \
  -d '{
    "name": "Ournix E2E Server",
    "description": "Automated QEMU E2E headless verification blueprint",
    "author": "e2e-bot",
    "tags": ["e2e", "server"],
    "spec": {
      "platform": "'"${OURNIX_VM_PLATFORM}"'",
      "profile": "headless-server",
      "art": "minimal-terminal",
      "compute": [],
      "modules": [],
      "diskLayout": "single-disk-ext4"
    }
  }')"
BP_CODE="$(echo "${BP_JSON}" | python3 -c "import sys,json; print(json.load(sys.stdin)['shortCode'])")"
echo "    Created Blueprint short code: ${BP_CODE}"

echo "==> 3. Verifying SvelteKit Blueprint page /b/${BP_CODE}..."
curl -sf "http://127.0.0.1:3000/b/${BP_CODE}" | grep -q "${BP_CODE}"
echo "    Web UI /b/${BP_CODE} verified."

echo "==> 4. Creating fresh 25G QCOW2 target disk..."
rm -f "${DISK_IMG}" "${OVMF_VARS}"
qemu-img create -f qcow2 "${DISK_IMG}" 25G >/dev/null
cp "${OVMF_VARS_SRC}" "${OVMF_VARS}"
chmod 0644 "${OVMF_VARS}"

ssh_exec() {
  local user="$1"
  shift
  ssh -i "${SSH_KEY}" -p 2222 \
    -o BatchMode=yes \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=5 \
    -o LogLevel=ERROR \
    "${user}@127.0.0.1" "$@"
}

wait_for_ssh() {
  local user="$1"
  local max_tries="$2"
  for i in $(seq 1 "${max_tries}"); do
    if ssh_exec "${user}" "true" 2>/dev/null; then
      return 0
    fi
    sleep 2
  done
  echo "Timed out waiting for SSH as ${user}@127.0.0.1:2222" >&2
  return 1
}

start_qemu() {
  local mode="$1"
  local log_file="$2"
  local args=()
  if [[ "${OURNIX_ARCH}" == "aarch64" ]]; then
    args=(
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
      -nographic
      -serial "file:${log_file}"
    )
    if [[ "${mode}" == "iso" ]]; then
      args+=(
        -device qemu-xhci
        -device usb-storage,drive=cdrom0,bootindex=1
        -drive "id=cdrom0,file=${ISO_PATH},format=raw,if=none,media=cdrom,readonly=on"
      )
    fi
  else
    args=(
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
      -nographic
      -serial "file:${log_file}"
    )
    if [[ "${mode}" == "iso" ]]; then
      args+=(-cdrom "${ISO_PATH}" -boot order=dc)
    fi
  fi
  "${OURNIX_QEMU_BIN}" "${args[@]}" >/dev/null 2>&1 &
  QEMU_PID=$!
}

stop_qemu() {
  local user="$1"
  ssh_exec "${user}" "sudo poweroff || poweroff" >/dev/null 2>&1 || true
  for _ in $(seq 30); do
    kill -0 "${QEMU_PID}" 2>/dev/null || break
    sleep 1
  done
  if kill -0 "${QEMU_PID}" 2>/dev/null; then
    kill "${QEMU_PID}" 2>/dev/null || true
    wait "${QEMU_PID}" 2>/dev/null || true
  fi
  QEMU_PID=""
}

echo "==> 5. Booting Ournix Generic E2E ISO in headless QEMU/KVM..."
start_qemu iso "${E2E_DIR}/qemu-iso.log"
wait_for_ssh root 90
echo "    Live ISO SSH reachable!"

echo "==> 6. Running ournix scan --json inside live ISO..."
SCAN_OUT="$(ssh_exec root "ournix scan --json")"
echo "${SCAN_OUT}" > "${E2E_DIR}/scan.json"
echo "${SCAN_OUT}" | python3 -c "import sys,json; d=json.load(sys.stdin); assert d['machine']=='vm', f'Expected vm machine, got {d}'; print('    Matched machine:', d['machine'])"

echo "==> 7. Installing Blueprint ${BP_CODE} inside live ISO from local HTTP binary cache..."
PUBKEY_STR="$(cat "${SSH_PUB}")"
CACHE_PUB_STR="$(cat "${CACHE_PUB}")"

ssh_exec root "ournix install \
  --blueprint '${BP_CODE}' \
  --api 'http://10.0.2.2:8000' \
  --hostname 'ournix-e2e' \
  --user 'brian' \
  --ssh-key '${PUBKEY_STR}' \
  --substituter 'http://10.0.2.2:8085' \
  --trusted-public-key '${CACHE_PUB_STR}' \
  --substituters-only \
  --yes" 2>&1 | tee "${E2E_DIR}/install.log"

if ! grep -q "10.0.2.2:8085" "${E2E_DIR}/install.log"; then
  echo "Error: expected install log to reference local cache 10.0.2.2:8085" >&2
  exit 1
fi

echo "==> 8. Powering off live ISO VM..."
stop_qemu root

echo "==> 9. Booting installed QCOW2 disk (no ISO)..."
start_qemu disk "${E2E_DIR}/qemu-boot.log"
wait_for_ssh brian 90
echo "    Installed system SSH reachable as brian@127.0.0.1:2222!"

echo "==> 10. Verifying installed NixOS system state..."
ssh_exec brian "set -euo pipefail
  echo 'hostname:' \$(hostname)
  test \"\$(hostname)\" = 'ournix-e2e'
  test -f /etc/nixos/flake.nix
  test -f /etc/ournix/manifest.json
  cat /etc/ournix/manifest.json
  grep -q 'headless-server' /etc/ournix/manifest.json
  grep -q 'minimal-terminal' /etc/ournix/manifest.json
  grep -q 'single-disk-ext4' /etc/ournix/manifest.json
  command -v zsh tmux nvim >/dev/null
  systemctl is-active sshd
  echo 'ALL_POST_INSTALL_CHECKS_PASSED'
"

echo "==> 11. Shutting down installed VM cleanly..."
stop_qemu brian
echo "==> Ournix full E2E QEMU proof PASSED!"
