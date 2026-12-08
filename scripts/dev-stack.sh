#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/detect-platform.sh
source "${REPO_ROOT}/scripts/detect-platform.sh"

PID_DIR="${REPO_ROOT}/.local-cache/pids"
CACHE_DIR="${REPO_ROOT}/.local-cache"
KEY_DIR="${CACHE_DIR}/keys"
SEC_KEY="${KEY_DIR}/ournix-local-1.sec"
PUB_KEY="${KEY_DIR}/ournix-local-1.pub"
ISO_DIR="${REPO_ROOT}/.local-cache/isos"
CATALOG_JSON="${REPO_ROOT}/wizard/testdata/catalog.json"

CACHE_PORT="${OURNIX_CACHE_PORT:-8085}"
API_PORT="${OURNIX_API_PORT:-8000}"
WEB_PORT="${OURNIX_WEB_PORT:-3000}"

cmd="${1:-status}"

ensure_keys() {
  mkdir -p "${KEY_DIR}" "${ISO_DIR}" "${PID_DIR}"
  if [[ ! -f "${SEC_KEY}" || ! -f "${PUB_KEY}" ]]; then
    if command -v nix-store >/dev/null 2>&1; then
      nix-store --generate-binary-cache-key "ournix-local-1" "${SEC_KEY}" "${PUB_KEY}"
    else
      echo "Note: nix-store not installed; skipping local binary cache signing key generation." >&2
    fi
  fi
}

populate_cache() {
  if ! command -v nix >/dev/null 2>&1; then
    echo "Error: nix is required to run init-cache (build ${OURNIX_NIX_SYSTEM} closures & E2E ISO)." >&2
    exit 1
  fi
  ensure_keys
  echo "==> Detected platform family: ${OURNIX_PLATFORM_FAMILY} (${OURNIX_NIX_SYSTEM})"
  echo "==> Exporting catalog.json..."
  nix eval "${REPO_ROOT}#catalog" --json > "${CATALOG_JSON}"

  echo "==> Building ${OURNIX_E2E_VM_ATTR} toplevel & diskoScript..."
  local toplevel disko_script
  toplevel="$(nix build --no-link --print-out-paths "${REPO_ROOT}#nixosConfigurations.${OURNIX_E2E_VM_ATTR}.config.system.build.toplevel")"
  disko_script="$(nix build --no-link --print-out-paths "${REPO_ROOT}#nixosConfigurations.${OURNIX_E2E_VM_ATTR}.config.system.build.diskoScript")"

  echo "==> Populating signed local binary cache at ${CACHE_DIR}..."
  local toplevel_drv disko_drv extra_paths
  toplevel_drv="$(nix eval --raw "${REPO_ROOT}#nixosConfigurations.${OURNIX_E2E_VM_ATTR}.config.system.build.toplevel.drvPath")"
  disko_drv="$(nix eval --raw "${REPO_ROOT}#nixosConfigurations.${OURNIX_E2E_VM_ATTR}.config.system.build.diskoScript.drvPath")"

  extra_paths="$(python3 - "${toplevel_drv}" "${disko_drv}" <<'PYEOF'
import json, os, subprocess, sys

ASSEMBLY_KEYS = (
    "nixos-system-", "etc", "system-path", "units", "unit-", "dbus-1",
    "tmpfiles.d", "activate", "dry-activate", "disko-", "wrapper", "hook",
    "check-", "stage-2", "boot.json", "install-grub", "switch-", "initrd",
    "home-manager", "udev", "fstab", "pam", "sysctl", "hosts", "x-restart",
)

TOOL_KEYS = (
    "stdenv", "perl", "lndir", "desktop-file-utils", "libxslt", "libcap",
    "python3", "bash", "gnused", "gnugrep", "gawk", "diffutils", "coreutils",
    "findutils", "gnutar", "gzip", "xz", "bzip2", "jq", "die-hook",
    "make-binary-wrapper", "make-shell-wrapper", "ensure-wrapper-integrity",
    "glibc", "binutils", "gcc", "expand-response-params", "gmp", "isl",
    "libmpc", "mpfr", "linux-headers", "libtirpc", "nfs-utils", "sysstat",
    "zfs-user", "builder.pl", "source-stdenv", "default-builder",
)

seen = set()
to_copy = set()

def show_batch(drvs):
    if not drvs:
        return {}
    raw = json.loads(subprocess.check_output(["nix", "derivation", "show", *drvs]).decode())
    return raw.get("derivations", raw)

frontier = {sys.argv[1], sys.argv[2]}
for depth in range(4):
    batch = [d for d in sorted(frontier) if d not in seen]
    if not batch:
        break
    seen.update(batch)
    info_map = show_batch(batch)
    next_frontier = set()
    for info in info_map.values():
        name_l = info.get("name", "").lower()
        if any(bad in name_l for bad in ("ghc", "rustc", "clang", "llvm", "webkit", "qtbase")):
            continue
        is_asm = any(k in name_l for k in ASSEMBLY_KEYS)
        is_tool = any(k in name_l for k in TOOL_KEYS)
        if depth == 0 or is_asm or is_tool:
            for oname, out in info.get("outputs", {}).items():
                if oname in ("doc", "devdoc", "man", "info", "debug", "src"):
                    continue
                p = out.get("path")
                if p:
                    full = p if p.startswith("/nix/store/") else "/nix/store/" + p
                    if os.path.exists(full):
                        to_copy.add(full)
        if depth == 0 or is_asm:
            for child in info.get("inputs", {}).get("drvs", {}).keys():
                cpath = child if child.startswith("/nix/store/") else "/nix/store/" + child
                cl = cpath.lower()
                if any(bad in cl for bad in ("ghc", "rustc", "clang", "llvm", "webkit", "qtbase")):
                    continue
                if (any(k in cl for k in ASSEMBLY_KEYS) or any(k in cl for k in TOOL_KEYS)) and cpath not in seen:
                    next_frontier.add(cpath)
    frontier = next_frontier

for p in sorted(to_copy):
    print(p)
PYEOF
)"

  # shellcheck disable=SC2086
  nix copy --to "file://${CACHE_DIR}?secret-key=${SEC_KEY}&compression=zstd" \
    "${toplevel}" \
    "${disko_script}" \
    ${extra_paths}

  echo "==> Building ${OURNIX_NIX_SYSTEM} e2e-iso..."
  local iso_out
  iso_out="$(nix build --no-link --print-out-paths "${REPO_ROOT}#packages.${OURNIX_NIX_SYSTEM}.e2e-iso")"
  local iso_file
  iso_file="$(find "${iso_out}/iso" -maxdepth 1 -name '*.iso' | head -n 1)"
  ln -sfn "${iso_file}" "${ISO_DIR}/ournix-e2e-${OURNIX_ARCH}.iso"
  ln -sfn "${iso_file}" "${ISO_DIR}/ournix-e2e.iso"
  echo "==> Cache ready. Pubkey: $(cat "${PUB_KEY}")"
  echo "==> ISO linked at ${ISO_DIR}/ournix-e2e-${OURNIX_ARCH}.iso"
}

start_stack() {
  ensure_keys
  mkdir -p "${PID_DIR}"

  "${REPO_ROOT}/scripts/pg-local.sh" start

  # 1. Local HTTP Binary Cache server
  if [[ -f "${PID_DIR}/cache.pid" ]] && kill -0 "$(cat "${PID_DIR}/cache.pid")" 2>/dev/null; then
    echo "Binary cache already running on 127.0.0.1:${CACHE_PORT}"
  else
    setsid python3 -m http.server "${CACHE_PORT}" --bind 127.0.0.1 --directory "${CACHE_DIR}" \
      </dev/null >"${CACHE_DIR}/cache-http.log" 2>&1 &
    echo $! > "${PID_DIR}/cache.pid"
    echo "Started binary cache on http://127.0.0.1:${CACHE_PORT}"
  fi

  # 2. FastAPI backend
  if [[ -f "${PID_DIR}/api.pid" ]] && kill -0 "$(cat "${PID_DIR}/api.pid")" 2>/dev/null; then
    echo "FastAPI already running on 127.0.0.1:${API_PORT}"
  else
    local pubkey=""
    [[ -f "${PUB_KEY}" ]] && pubkey="$(cat "${PUB_KEY}")"
    setsid env \
      OURNIX_CATALOG_PATH="${CATALOG_JSON}" \
      OURNIX_ISO_DIR="${ISO_DIR}" \
      OURNIX_CACHE_URL="http://127.0.0.1:${CACHE_PORT}" \
      OURNIX_CACHE_PUBKEY="${pubkey}" \
      uv run --offline --directory "${REPO_ROOT}/web/backend" \
      uvicorn ournix_api.main:app --host 127.0.0.1 --port "${API_PORT}" \
      </dev/null >"${CACHE_DIR}/api.log" 2>&1 &
    echo $! > "${PID_DIR}/api.pid"
    echo "Started FastAPI on http://127.0.0.1:${API_PORT}"
  fi

  # 3. SvelteKit frontend
  if [[ ! -d "${REPO_ROOT}/web/frontend/build" ]]; then
    echo "Building SvelteKit frontend..."
    (cd "${REPO_ROOT}/web/frontend" && npm run build)
  fi
  if [[ -f "${PID_DIR}/web.pid" ]] && kill -0 "$(cat "${PID_DIR}/web.pid")" 2>/dev/null; then
    echo "SvelteKit already running on 127.0.0.1:${WEB_PORT}"
  else
    setsid env \
      HOST=127.0.0.1 \
      PORT="${WEB_PORT}" \
      OURNIX_BACKEND_URL="http://127.0.0.1:${API_PORT}" \
      node "${REPO_ROOT}/web/frontend/build" \
      </dev/null >"${CACHE_DIR}/web.log" 2>&1 &
    echo $! > "${PID_DIR}/web.pid"
    echo "Started SvelteKit on http://127.0.0.1:${WEB_PORT}"
  fi

  for _ in $(seq 30); do
    if curl -sf "http://127.0.0.1:${API_PORT}/api/health" >/dev/null \
       && curl -sf "http://127.0.0.1:${WEB_PORT}/" >/dev/null \
       && curl -sf "http://127.0.0.1:${CACHE_PORT}/nix-cache-info" >/dev/null 2>&1 || true; then
      if curl -sf "http://127.0.0.1:${API_PORT}/api/health" >/dev/null && curl -sf "http://127.0.0.1:${WEB_PORT}/" >/dev/null; then
        echo "Ournix prototype stack is UP!"
        return 0
      fi
    fi
    sleep 0.5
  done
  echo "Warning: stack startup timed out; inspect ${CACHE_DIR}/*.log" >&2
  return 1
}

stop_pid() {
  local name="$1"
  local pf="${PID_DIR}/${name}.pid"
  if [[ -f "${pf}" ]]; then
    local pid
    pid="$(cat "${pf}")"
    if kill -0 "${pid}" 2>/dev/null; then
      kill -- -"${pid}" 2>/dev/null || kill "${pid}" 2>/dev/null || true
      for _ in $(seq 10); do
        kill -0 "${pid}" 2>/dev/null || break
        sleep 0.2
      done
      kill -9 -- -"${pid}" 2>/dev/null || kill -9 "${pid}" 2>/dev/null || true
    fi
    rm -f "${pf}"
    echo "Stopped ${name}"
  fi
}

stop_stack() {
  stop_pid web
  stop_pid api
  stop_pid cache
  "${REPO_ROOT}/scripts/pg-local.sh" stop >/dev/null 2>&1 || true
  echo "Ournix prototype stack stopped."
}

status_stack() {
  for svc in cache api web; do
    local pf="${PID_DIR}/${svc}.pid"
    if [[ -f "${pf}" ]] && kill -0 "$(cat "${pf}")" 2>/dev/null; then
      echo "${svc}: running (pid $(cat "${pf}"))"
    else
      echo "${svc}: stopped"
    fi
  done
  "${REPO_ROOT}/scripts/pg-local.sh" status || true
}

case "${cmd}" in
  init-cache) populate_cache ;;
  start) start_stack ;;
  stop) stop_stack ;;
  status) status_stack ;;
  *)
    echo "Usage: $0 {init-cache|start|stop|status}" >&2
    exit 1
    ;;
esac
