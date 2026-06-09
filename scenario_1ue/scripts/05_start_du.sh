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

sudo "${SRSDU}" -c "${CONFIG}"
