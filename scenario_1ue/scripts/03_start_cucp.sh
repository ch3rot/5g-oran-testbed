#!/bin/bash
# =============================================================================
# 03_start_cucp.sh — Start CU-CP (Central Unit - Control Plane)
# =============================================================================
# Prerequisites:
#   - Open5GS running (01_start_core.sh) and healthy
#   - RIC running (02_start_ric.sh)
#
# Wait for:
#   "N2 setup successful" in output before starting CU-UP (04)
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srscucp.yaml")"

# Load binary paths from root .env
source "${ROOT_DIR}/.env"

echo ""
echo "============================================================"
echo "  [03] Starting CU-CP"
echo "  Binary : ${SRSCUCP}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

sudo "${SRSCUCP}" -c "${CONFIG}"
