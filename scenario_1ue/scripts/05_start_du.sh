#!/bin/bash
# =============================================================================
# 05_start_du.sh — Start DU (Distributed Unit)
# =============================================================================
# Prerequisites:
#   - CU-CP running (03) and CU-UP running (04) with "E1 Setup Response"
#
# The DU will:
#   1. Connect to CU-CP via F1AP (127.0.10.1)
#   2. Send E2 Setup Request to the RIC
#   3. Open ZMQ ports for the UE (tcp://127.0.0.2:2000/2001)
#
# Wait for:
#   "F1 Setup Response" and "E2 Setup Response" before starting UE (07)
#
# Performance tip: run srsran_performance first (once per session):
#   sudo <srsRAN_Project_root>/scripts/srsran_performance
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srsdu.yaml")"

source "${ROOT_DIR}/.env"

echo ""
echo "============================================================"
echo "  [05] Starting DU"
echo "  Binary : ${SRSDU}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

sudo "${SRSDU}" -c "${CONFIG}"
