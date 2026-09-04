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
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"

# Load binary paths and SDR config from root .env if it exists
if [ -f "${ROOT_DIR}/.env" ]; then
  source "${ROOT_DIR}/.env"
fi

# Default xApp parameters (override via env vars)
E2_NODE_ID="${E2_NODE_ID:-gnbd_214_05_000019b_5}"
REPORT_PERIOD="${REPORT_PERIOD:-1000}"
GRANUL_PERIOD="${GRANUL_PERIOD:-1000}"
USRP_RX_GAIN="${USRP_RX_GAIN:-45}"
USRP_CAL_OFFSET="${USRP_CAL_OFFSET:-35}"
CSV_OUTPUT="${CSV_OUTPUT:-network_telemetry_pusch_power.csv}"

echo ""
echo "============================================================"
echo "  [08] Starting network_monitor_xapp"
echo "  E2 node     : ${E2_NODE_ID}"
echo "  Period      : ${REPORT_PERIOD} ms"
echo "  Rx Gain     : ${USRP_RX_GAIN} dB"
echo "  Cal Offset  : ${USRP_CAL_OFFSET} dB"
echo "  CSV Output  : ${CSV_OUTPUT}"
echo "============================================================"
echo ""

cd "${RIC_DIR}"
docker compose exec python_xapp_runner \
  ./network_monitor_xapp.py \
  --e2_node_id "${E2_NODE_ID}" \
  --report_period "${REPORT_PERIOD}" \
  --granul_period "${GRANUL_PERIOD}" \
  --rx_gain "${USRP_RX_GAIN}" \
  --cal_offset "${USRP_CAL_OFFSET}" \
  --csv_output "${CSV_OUTPUT}"

