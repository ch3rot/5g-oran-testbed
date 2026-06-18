#!/bin/bash
# =============================================================================
# 05_start_du.sh — Start DU (Distributed Unit)
# =============================================================================
# Prerequisites:
#   - Combined CU running (shared/scripts/03_start_cu.sh) and connected to AMF
#
# The DU will:
#   1. Connect to CU via F1AP (127.0.10.1)
#   2. Send E2 Setup Request to the RIC
#   3. Open ZMQ ports for the UE (tcp://127.0.0.2:2000/2001)
#
# Wait for:
#   "F1 Setup Response" and "E2 Setup Response" before starting UE (07)
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srsdu.yaml")"

# Load binary paths from root .env if it exists
if [ -f "${ROOT_DIR}/.env" ]; then
  source "${ROOT_DIR}/.env"
fi

SRSDU="${SRSDU:-srsdu}"

echo ""
echo "============================================================"
echo "  [05] Starting DU"
echo "  Binary : ${SRSDU}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

# Exec du with parameters from .env if defined
sudo "${SRSDU}" -c "${CONFIG}" \
  --ru_sdr.rx_gain "${USRP_RX_GAIN:-45}" \
  --ru_sdr.tx_gain "${USRP_TX_GAIN:-75}" \
  --cell_cfg.channel_bandwidth_MHz "${USRP_BW_MHZ:-5}" \
  --ru_sdr.srate "${USRP_SRATE:-23.04}"


