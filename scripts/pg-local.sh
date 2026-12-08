#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PG_ROOT="${REPO_ROOT}/.local-pg"
PG_DATA="${PG_ROOT}/data"
PG_RUN="${PG_ROOT}/run"
PG_LOG="${PG_ROOT}/postgres.log"
PG_PORT="${OURNIX_PG_PORT:-5433}"

cmd="${1:-status}"

ensure_init() {
  mkdir -p "${PG_ROOT}" "${PG_RUN}"
  if [[ ! -f "${PG_DATA}/PG_VERSION" ]]; then
    initdb -D "${PG_DATA}" -U ournix --auth=trust --encoding=UTF8 --locale=C.UTF-8 >/dev/null
    cat >> "${PG_DATA}/postgresql.conf" <<EOF
listen_addresses = '127.0.0.1'
port = ${PG_PORT}
unix_socket_directories = '${PG_RUN}'
EOF
  fi
}

case "${cmd}" in
  start)
    ensure_init
    if pg_ctl -D "${PG_DATA}" status >/dev/null 2>&1; then
      echo "PostgreSQL already running on 127.0.0.1:${PG_PORT}"
    else
      pg_ctl -D "${PG_DATA}" -l "${PG_LOG}" -o "-p ${PG_PORT} -k ${PG_RUN}" start
    fi
    if ! psql -h 127.0.0.1 -p "${PG_PORT}" -U ournix -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='ournix'" | grep -q 1; then
      createdb -h 127.0.0.1 -p "${PG_PORT}" -U ournix ournix
    fi
    echo "PostgreSQL ready: postgresql+psycopg://ournix@127.0.0.1:${PG_PORT}/ournix"
    ;;
  stop)
    if pg_ctl -D "${PG_DATA}" status >/dev/null 2>&1; then
      pg_ctl -D "${PG_DATA}" stop -m fast
    fi
    ;;
  status)
    pg_ctl -D "${PG_DATA}" status
    ;;
  *)
    echo "Usage: $0 {start|stop|status}" >&2
    exit 1
    ;;
esac
