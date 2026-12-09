#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/detect-platform.sh
source "${REPO_ROOT}/scripts/detect-platform.sh"

if [[ -S /nix/var/nix/daemon-socket/socket ]]; then
  export NIX_REMOTE="${NIX_REMOTE:-daemon}"
fi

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

usage() {
  cat <<EOF
Ournix local prototype stack manager (PostgreSQL, signed HTTP binary cache, FastAPI, SvelteKit).

Usage:
  $0 <command> [options]

Commands:
  start [--dev|--prod]   Start the local prototype stack (default: --dev hot-reload)
  stop                   Stop all running stack services cleanly
  restart [--dev|--prod] Restart the stack in the selected mode
  status                 Show process status and active mode
  init-cache             Populate local signed binary cache and build the E2E ISO
  help, -h, --help       Show this help message and exit

Start Options:
  --dev                  Hot-reload workflow: uvicorn --reload + vite dev (default)
  --prod                 Production build workflow: uvicorn + node build/ server
  -h, --help             Show this help message and exit

Environment Variables:
  OURNIX_STACK_MODE      Default start mode ("dev" or "prod", default: dev)
  OURNIX_WEB_PORT        SvelteKit frontend port (default: 3000)
  OURNIX_API_PORT        FastAPI backend port (default: 8000)
  OURNIX_CACHE_PORT      Local Nix binary cache HTTP port (default: 8085)

Examples:
  $0 start               Start with FastAPI + SvelteKit hot-reload enabled
  $0 start --prod        Build production SvelteKit bundle and start stack
  $0 status              Inspect running services and active mode
  $0 stop                Stop all services
EOF
}

cmd="${1:-}"
if [[ -z "${cmd}" ]]; then
  usage >&2
  exit 1
fi
shift || true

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
  if [[ ! -f "${REPO_ROOT}/.e2e/id_ed25519" ]]; then
    echo "==> Generating throwaway E2E SSH keypair at .e2e/id_ed25519..."
    mkdir -p "${REPO_ROOT}/.e2e"
    ssh-keygen -t ed25519 -N "" -C "ournix-e2e-test" -f "${REPO_ROOT}/.e2e/id_ed25519" >/dev/null
    cp "${REPO_ROOT}/.e2e/id_ed25519.pub" "${REPO_ROOT}/scripts/e2e-test-key.pub"
  fi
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

def norm(p):
    return p if p.startswith("/nix/store/") else "/nix/store/" + p

def show_batch(drvs):
    if not drvs:
        return {}
    raw = json.loads(subprocess.check_output(["nix", "derivation", "show", *drvs]).decode())
    dmap = raw.get("derivations", raw)
    return {norm(k): v for k, v in dmap.items()}

def is_local_only(info):
    env = info.get("env", {})
    sa = info.get("structuredAttrs") or {}
    return (
        sa.get("allowSubstitutes") is False
        or sa.get("preferLocalBuild") is True
        or env.get("allowSubstitutes") in ("", "0", "false")
        or env.get("preferLocalBuild") in ("1", "true")
    )

roots = {norm(sys.argv[1]), norm(sys.argv[2])}
seen = set()
to_copy = set()
frontier = set(roots)

while frontier:
    batch = sorted(d for d in frontier if d not in seen)
    if not batch:
        break
    seen.update(batch)
    info_map = show_batch(batch)
    child_reqs = {}
    for dpath, info in info_map.items():
        if not (dpath in roots or is_local_only(info)):
            continue
        for cdrv, req in info.get("inputs", {}).get("drvs", {}).items():
            cf = norm(cdrv)
            outs = req.get("outputs", []) if isinstance(req, dict) else req
            child_reqs.setdefault(cf, set()).update(outs)
    if not child_reqs:
        break
    child_info_map = show_batch(sorted(child_reqs.keys()))
    next_frontier = set()
    for cf, req_outs in child_reqs.items():
        cinfo = child_info_map.get(cf)
        if not cinfo:
            continue
        for oname in req_outs:
            op = cinfo.get("outputs", {}).get(oname, {}).get("path")
            if op:
                full = norm(op)
                if os.path.exists(full):
                    to_copy.add(full)
        if is_local_only(cinfo) and cf not in seen:
            next_frontier.add(cf)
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

port_in_use() {
  local port="$1"
  python3 - "${port}" <<'PYEOF'
import socket, sys
port = int(sys.argv[1])
with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
    s.settimeout(0.2)
    sys.exit(0 if s.connect_ex(("127.0.0.1", port)) == 0 else 1)
PYEOF
}

port_listener_pids() {
  local port="$1"
  ss -ltnp "sport = :${port}" 2>/dev/null | grep -oE 'pid=[0-9]+' | cut -d= -f2 | sort -u || true
}

find_repo_listener_pids() {
  local port="$1"
  local raw_pids
  raw_pids="$(port_listener_pids "${port}")"
  [[ -z "${raw_pids}" ]] && return 0

  python3 - "${REPO_ROOT}" ${raw_pids} <<'PYEOF'
import os, sys

repo = os.path.realpath(sys.argv[1])
pids = sys.argv[2:]
WRAPPER_COMMS = {"uv", "npm", "uvicorn", "node", "python", "python3"}

def read_proc(pid):
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            cmd = f.read().replace(b"\x00", b" ").decode("utf-8", "replace").strip()
        with open(f"/proc/{pid}/stat", "r", encoding="utf-8", errors="replace") as f:
            stat = f.read()
        rp = stat.rfind(")")
        comm = stat[stat.find("(") + 1:rp] if "(" in stat and rp > 0 else ""
        ppid = stat[rp + 2:].split()[1] if rp > 0 else ""
        cwd = os.path.realpath(f"/proc/{pid}/cwd")
        return cmd, comm, ppid, cwd
    except OSError:
        return "", "", "", ""

def is_repo_proc(cmd, cwd):
    return (
        repo in cmd
        or "ournix_api.main:app" in cmd
        or cwd == repo
        or cwd.startswith(repo + "/")
    )

found = []
for pid in pids:
    cmd, comm, ppid, cwd = read_proc(pid)
    if not cmd:
        continue
    if is_repo_proc(cmd, cwd):
        found.append(pid)
        if ppid and ppid != "1":
            pcmd, pcomm, _, pcwd = read_proc(ppid)
            if pcomm in WRAPPER_COMMS and is_repo_proc(pcmd, pcwd) and ppid not in found:
                found.append(ppid)

for p in found:
    print(p)
PYEOF
}

describe_port_owner() {
  local port="$1"
  local pid
  pid="$(port_listener_pids "${port}" | head -n 1)"
  if [[ -n "${pid}" && -r "/proc/${pid}/cmdline" ]]; then
    local cmd
    cmd="$(tr '\0' ' ' < "/proc/${pid}/cmdline" 2>/dev/null | cut -c1-120)"
    echo "pid ${pid} (${cmd})"
  fi
}

check_port_available() {
  local svc="$1"
  local port="$2"
  local pf="${PID_DIR}/${svc}.pid"
  if [[ -f "${pf}" ]] && kill -0 "$(cat "${pf}")" 2>/dev/null; then
    return 0
  fi
  if port_in_use "${port}"; then
    local owner repo_orphans
    owner="$(describe_port_owner "${port}")"
    repo_orphans="$(find_repo_listener_pids "${port}")"
    echo "Error: 127.0.0.1:${port} (${svc}) is already in use${owner:+ by ${owner}}." >&2
    if [[ -n "${repo_orphans}" ]]; then
      echo "Found an untracked Ournix stack process; run '$0 stop' first or override OURNIX_WEB_PORT / OURNIX_API_PORT / OURNIX_CACHE_PORT." >&2
    else
      echo "Stop the existing process or override the port via OURNIX_WEB_PORT / OURNIX_API_PORT / OURNIX_CACHE_PORT." >&2
    fi
    return 1
  fi
}

start_stack() {
  local mode="${OURNIX_STACK_MODE:-dev}"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dev)
        mode="dev"
        shift
        ;;
      --prod)
        mode="prod"
        shift
        ;;
      -h|--help|help)
        usage
        exit 0
        ;;
      *)
        echo "Error: unknown option '$1' for start" >&2
        echo "Run '$0 --help' for usage." >&2
        exit 1
        ;;
    esac
  done

  if [[ "${mode}" != "dev" && "${mode}" != "prod" ]]; then
    echo "Error: invalid mode '${mode}' (expected 'dev' or 'prod')" >&2
    exit 1
  fi

  local mode_label="dev (hot-reload)"
  [[ "${mode}" == "prod" ]] && mode_label="prod"

  ensure_keys
  mkdir -p "${PID_DIR}"

  check_port_available cache "${CACHE_PORT}" || return 1
  check_port_available api "${API_PORT}" || return 1
  check_port_available web "${WEB_PORT}" || return 1

  echo "${mode}" > "${PID_DIR}/mode"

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
    local -a uvicorn_args=(ournix_api.main:app --host 127.0.0.1 --port "${API_PORT}")
    if [[ "${mode}" == "dev" ]]; then
      uvicorn_args+=(--reload --reload-dir "${REPO_ROOT}/web/backend/ournix_api")
    fi
    setsid env \
      OURNIX_CATALOG_PATH="${CATALOG_JSON}" \
      OURNIX_ISO_DIR="${ISO_DIR}" \
      OURNIX_UPLOAD_DIR="${CACHE_DIR}/uploads" \
      OURNIX_CACHE_URL="http://127.0.0.1:${CACHE_PORT}" \
      OURNIX_CACHE_PUBKEY="${pubkey}" \
      uv run --offline --directory "${REPO_ROOT}/web/backend" \
      uvicorn "${uvicorn_args[@]}" \
      </dev/null >"${CACHE_DIR}/api.log" 2>&1 &
    echo $! > "${PID_DIR}/api.pid"
    echo "Started FastAPI [${mode_label}] on http://127.0.0.1:${API_PORT}"
  fi

  # 3. SvelteKit frontend
  if [[ -f "${PID_DIR}/web.pid" ]] && kill -0 "$(cat "${PID_DIR}/web.pid")" 2>/dev/null; then
    echo "SvelteKit already running on 127.0.0.1:${WEB_PORT}"
  else
    if [[ "${mode}" == "dev" ]]; then
      setsid env \
        OURNIX_BACKEND_URL="http://127.0.0.1:${API_PORT}" \
        npm --prefix "${REPO_ROOT}/web/frontend" run dev -- \
        --host 127.0.0.1 --port "${WEB_PORT}" --strictPort \
        </dev/null >"${CACHE_DIR}/web.log" 2>&1 &
    else
      if [[ ! -d "${REPO_ROOT}/web/frontend/build" ]]; then
        echo "Building SvelteKit frontend..."
        (cd "${REPO_ROOT}/web/frontend" && npm run build)
      fi
      setsid env \
        HOST=127.0.0.1 \
        PORT="${WEB_PORT}" \
        OURNIX_BACKEND_URL="http://127.0.0.1:${API_PORT}" \
        node "${REPO_ROOT}/web/frontend/build" \
        </dev/null >"${CACHE_DIR}/web.log" 2>&1 &
    fi
    echo $! > "${PID_DIR}/web.pid"
    echo "Started SvelteKit [${mode_label}] on http://127.0.0.1:${WEB_PORT}"
  fi

  for _ in $(seq 60); do
    if ! kill -0 "$(cat "${PID_DIR}/api.pid")" 2>/dev/null || ! kill -0 "$(cat "${PID_DIR}/web.pid")" 2>/dev/null; then
      echo "Error: a stack service exited unexpectedly during startup; inspect ${CACHE_DIR}/*.log" >&2
      return 1
    fi
    if curl -sf --max-time 2 "http://127.0.0.1:${API_PORT}/api/health" >/dev/null \
       && curl -sf --max-time 5 "http://127.0.0.1:${WEB_PORT}/" >/dev/null; then
      echo "Ournix prototype stack is UP (${mode_label})!"
      echo "  Web UI:       http://127.0.0.1:${WEB_PORT}"
      echo "  API:          http://127.0.0.1:${API_PORT}/api/health"
      echo "  Binary Cache: http://127.0.0.1:${CACHE_PORT}"
      return 0
    fi
    sleep 0.5
  done
  echo "Warning: stack startup timed out; inspect ${CACHE_DIR}/*.log" >&2
  return 1
}

terminate_pid() {
  local pid="$1"
  local use_group="${2:-false}"
  if kill -0 "${pid}" 2>/dev/null; then
    if [[ "${use_group}" == "true" ]]; then
      kill -- -"${pid}" 2>/dev/null || kill "${pid}" 2>/dev/null || true
    else
      kill "${pid}" 2>/dev/null || true
    fi
    for _ in $(seq 10); do
      kill -0 "${pid}" 2>/dev/null || break
      sleep 0.2
    done
    if [[ "${use_group}" == "true" ]]; then
      kill -9 -- -"${pid}" 2>/dev/null || kill -9 "${pid}" 2>/dev/null || true
    else
      kill -9 "${pid}" 2>/dev/null || true
    fi
  fi
}

stop_pid() {
  local name="$1"
  local port="${2:-}"
  local pf="${PID_DIR}/${name}.pid"
  if [[ -f "${pf}" ]]; then
    local pid
    pid="$(cat "${pf}")"
    terminate_pid "${pid}" true
    rm -f "${pf}"
    echo "Stopped ${name}"
  fi
  if [[ -n "${port}" ]]; then
    local orphans
    orphans="$(find_repo_listener_pids "${port}")"
    for opid in ${orphans}; do
      if kill -0 "${opid}" 2>/dev/null; then
        terminate_pid "${opid}" false
        echo "Stopped ${name} (orphaned pid ${opid})"
      fi
    done
  fi
}

stop_stack() {
  stop_pid web "${WEB_PORT}"
  stop_pid api "${API_PORT}"
  stop_pid cache "${CACHE_PORT}"
  rm -f "${PID_DIR}/mode"
  "${REPO_ROOT}/scripts/pg-local.sh" stop >/dev/null 2>&1 || true
  echo "Ournix prototype stack stopped."
}

svc_port() {
  case "$1" in
    cache) echo "${CACHE_PORT}" ;;
    api) echo "${API_PORT}" ;;
    web) echo "${WEB_PORT}" ;;
  esac
}

status_stack() {
  if [[ -f "${PID_DIR}/mode" ]]; then
    local m
    m="$(cat "${PID_DIR}/mode")"
    if [[ "${m}" == "dev" ]]; then
      echo "mode: dev (hot-reload)"
    else
      echo "mode: ${m}"
    fi
  fi
  for svc in cache api web; do
    local pf="${PID_DIR}/${svc}.pid"
    local port
    port="$(svc_port "${svc}")"
    if [[ -f "${pf}" ]] && kill -0 "$(cat "${pf}")" 2>/dev/null; then
      echo "${svc}: running (pid $(cat "${pf}"), port ${port})"
    else
      local orphan
      orphan="$(find_repo_listener_pids "${port}" | head -n 1)"
      if [[ -n "${orphan}" ]]; then
        echo "${svc}: running (untracked pid ${orphan}, port ${port})"
      else
        echo "${svc}: stopped"
      fi
    fi
  done
  "${REPO_ROOT}/scripts/pg-local.sh" status || true
}

case "${cmd}" in
  init-cache)
    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
      usage
      exit 0
    fi
    populate_cache
    ;;
  start) start_stack "$@" ;;
  stop)
    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
      usage
      exit 0
    fi
    stop_stack
    ;;
  restart)
    stop_stack
    start_stack "$@"
    ;;
  status)
    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
      usage
      exit 0
    fi
    status_stack
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    echo "Error: unknown command '${cmd}'" >&2
    echo >&2
    usage >&2
    exit 1
    ;;
esac
