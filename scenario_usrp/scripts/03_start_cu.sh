#!/bin/bash
# =============================================================================
# 03_start_cu.sh — Start Combined CU (Control Plane + User Plane)
# =============================================================================
# Prerequisites:
#   - Open5GS running (01_start_core.sh) and healthy
#   - RIC running (02_start_ric.sh)
#
# Wait for:
#   "N2 setup successful" and "AMF connected" in output before starting DU (05)
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srscu.yaml")"


# Load binary paths from root .env if it exists
if [ -f "${ROOT_DIR}/.env" ]; then
  source "${ROOT_DIR}/.env"
fi

SRSCU="${SRSCU:-srscu}"

echo ""
echo "============================================================"
echo "  [03] Starting Combined CU"
echo "  Binary : ${SRSCU}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

sudo "${SRSCU}" -c "${CONFIG}"
