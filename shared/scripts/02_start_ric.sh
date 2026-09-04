#!/bin/bash
# =============================================================================
# 02_start_ric.sh — Start Near-RT RIC (O-RAN SC)
# =============================================================================
# Starts the RIC platform: e2term, e2mgr, submgr, appmgr, dbaas, rtmgr_sim,
# and python_xapp_runner.
#
# The RIC must be running before starting CU-CP, CU-UP, or DU.
# Wait for all containers to be healthy before proceeding.
#
# Key IPs (docker ric_network 10.0.2.0/24):
#   e2term         : 10.0.2.10  — E2 termination (port 36421/sctp mapped to host)
#   e2mgr          : 10.0.2.11
#   submgr         : 10.0.2.13
#   python_xapp_runner : 10.0.2.20
# =============================================================================
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RIC_DIR="$(realpath "${SCRIPT_DIR}/../ric")"

FOREGROUND=""
for arg in "$@"; do
  if [ "$arg" = "-f" ] || [ "$arg" = "--foreground" ]; then
    FOREGROUND="yes"
  fi
done

echo ""
echo "============================================================"
echo "  [02] Starting Near-RT RIC"
echo "  Directory: ${RIC_DIR}"
if [ "$FOREGROUND" = "yes" ]; then
  echo "  Mode     : Foreground"
else
  echo "  Mode     : Background (Detached)"
fi
echo "============================================================"

cd "${RIC_DIR}"
if [ "$FOREGROUND" = "yes" ]; then
  docker compose up --build
else
  # E2Term emits E2_TERM_INIT over RMR on startup. Bring up the RMR receiver
  # first so this initial message is not lost in a startup race.
  docker compose up -d --build dbaas rtmgr_sim

  for _ in $(seq 1 30); do
    if [ "$(docker inspect -f '{{.State.Health.Status}}' ric_dbaas 2>/dev/null || true)" = "healthy" ]; then
      break
    fi
    sleep 1
  done
  if [ "$(docker inspect -f '{{.State.Health.Status}}' ric_dbaas 2>/dev/null || true)" != "healthy" ]; then
    echo "ERROR: ric_dbaas no alcanzó el estado healthy." >&2
    exit 1
  fi

  docker compose up -d e2mgr submgr appmgr python_xapp_runner
  for _ in $(seq 1 30); do
    if docker logs ric_e2mgr 2>&1 | grep -q 'p=tcp:3801'; then
      break
    fi
    sleep 1
  done
  if ! docker logs ric_e2mgr 2>&1 | grep -q 'p=tcp:3801'; then
    echo "ERROR: ric_e2mgr no abrió RMR en el puerto 3801." >&2
    exit 1
  fi

  docker compose up -d e2term
  echo ""
  echo "  RIC containers started. Check status:"
  echo "  docker compose -f ${RIC_DIR}/docker-compose.yml ps"
  echo ""
  echo "  NOTE: The RIC enforces a 60s wait after a node disconnects."
  echo "  If CU/DU previously crashed, wait 60s before starting them."
fi
