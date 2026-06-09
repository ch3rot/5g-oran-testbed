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
  docker compose up -d --build
  echo ""
  echo "  RIC containers started. Check status:"
  echo "  docker compose -f ${RIC_DIR}/docker-compose.yml ps"
  echo ""
  echo "  NOTE: The RIC enforces a 60s wait after a node disconnects."
  echo "  If CU/DU previously crashed, wait 60s before starting them."
fi
