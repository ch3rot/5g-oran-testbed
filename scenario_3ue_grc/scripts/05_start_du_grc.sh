#!/bin/bash
# =============================================================================
# 05_start_du_grc.sh — Start srsdu with GRC configurations
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/srsdu_grc.yaml")"

# Load binary paths from root .env if it exists
if [ -f "${ROOT_DIR}/.env" ]; then
  source "${ROOT_DIR}/.env"
fi

SRSDU="${SRSDU:-srsdu}"

echo ""
echo "============================================================"
echo "  Starting DU for GRC Scenario"
echo "  Binary : ${SRSDU}"
echo "  Config : ${CONFIG}"
echo "============================================================"
echo ""

sudo "${SRSDU}" -c "${CONFIG}"
