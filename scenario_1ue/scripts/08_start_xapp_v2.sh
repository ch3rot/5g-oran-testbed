#!/bin/bash
# =============================================================================
# 08_start_xapp_v2.sh — Start network_monitor_xapp_v2 inside the RIC container
# =============================================================================
# Prerequisites:
#   - RIC running (02_start_ric.sh) with docker-compose.override.yml loaded
#   - At least one E2 node connected (CU-CP, CU-UP, or DU)
#   - UE attached and generating traffic (for per-UE metrics)
#
# The xApp v2 subscribes to the DU via E2SM-KPM Report Style 4 and parses
# /tmp/du.log to display RSRP, DL volume, DL throughput, active UEs, and
# real-time Timing Advance (TA).
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RIC_DIR="$(realpath "${SCRIPT_DIR}/../../shared/ric")"

# Default xApp parameters (override via env vars)
E2_NODE_ID="${E2_NODE_ID:-gnbd_001_001_00019b_0}"
REPORT_PERIOD="${REPORT_PERIOD:-1000}"
GRANUL_PERIOD="${GRANUL_PERIOD:-1000}"
DU_LOG="${DU_LOG:-/tmp/du.log}"

echo ""
echo "============================================================"
echo "  [08] Starting network_monitor_xapp_v2 (with Timing Advance)"
echo "  E2 node  : ${E2_NODE_ID}"
# For security/readability, let's keep terminal prints clean
echo "  Period   : ${REPORT_PERIOD} ms"
echo "  DU Log   : ${DU_LOG}"
echo "============================================================"
echo ""

cd "${RIC_DIR}"
docker compose exec python_xapp_runner \
  python3 ./network_monitor_xapp_v2.py \
  --e2_node_id "${E2_NODE_ID}" \
  --report_period "${REPORT_PERIOD}" \
  --granul_period "${GRANUL_PERIOD}" \
  --du_log "${DU_LOG}"
