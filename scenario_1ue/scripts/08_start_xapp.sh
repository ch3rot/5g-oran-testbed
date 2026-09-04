#!/bin/bash
# =============================================================================
# 08_start_xapp.sh — Start network_monitor_xapp inside the RIC container
# =============================================================================
# Prerequisites:
#   - RIC running (02_start_ric.sh)
#   - At least one E2 node connected (CU-CP, CU-UP, or DU)
#   - UE attached and generating traffic (for per-UE metrics)
#
# The xApp subscribes to the DU via E2SM-KPM Report Style 4 and prints
# per-UE metrics every report_period ms:
#   - Estimación de potencia PUSCH recibida en la DU (no RSRP DL)
#   - DL volume (RLC level)
#   - DL throughput (kbps)
#   - Active UE count (derived)
#
# If no metrics appear on first run, restart — known platform issue.
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RIC_DIR="$(realpath "${SCRIPT_DIR}/../../shared/ric")"

# Default xApp parameters (override via env vars)
E2_NODE_ID="${E2_NODE_ID:-gnbd_001_001_00019b_0}"
REPORT_PERIOD="${REPORT_PERIOD:-1000}"
GRANUL_PERIOD="${GRANUL_PERIOD:-1000}"
CSV_OUTPUT="${CSV_OUTPUT:-/opt/results/scenario_1ue/manual_capture_pusch_power.csv}"

mkdir -p "${RIC_DIR}/../../scenario_1ue/results"
echo ""
echo "============================================================"
echo "  [08] Starting network_monitor_xapp"
echo "  E2 node  : ${E2_NODE_ID}"
echo "  Period   : ${REPORT_PERIOD} ms"
echo "  CSV      : ${CSV_OUTPUT}"
echo "============================================================"
echo ""

cd "${RIC_DIR}"
docker compose exec python_xapp_runner \
  ./network_monitor_xapp.py \
  --e2_node_id "${E2_NODE_ID}" \
  --report_period "${REPORT_PERIOD}" \
  --granul_period "${GRANUL_PERIOD}" \
  --csv_output "${CSV_OUTPUT}"
