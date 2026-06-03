#!/bin/bash
# =============================================================================
# 04_start_cuup.sh — Start CU-UP (Central Unit - User Plane)
# =============================================================================
# Prerequisites:
#   - CU-CP running (03) and showing "N2 setup successful"
#
# Wait for:
#   "E1 Setup Response" in output before starting DU (05)
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srscuup.yaml")"

source "${ROOT_DIR}/.env"

echo ""
echo "============================================================"
echo "  [04] Starting CU-UP"
echo "  Binary : ${SRSCUUP}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

sudo "${SRSCUUP}" -c "${CONFIG}"
