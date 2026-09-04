#!/bin/bash
# =============================================================================
# 07_start_ue.sh — Start srsUE instance (UE1, UE2, or UE3)
# =============================================================================
# Usage:
#   sudo ./07_start_ue.sh <ue_id> (where ue_id is 1, 2, or 3)
# =============================================================================
set -e

if [ -z "$1" ]; then
  echo "Error: Missing UE ID."
  echo "Usage: $0 <ue_id> (where ue_id is 1, 2, or 3)"
  exit 1
fi

UE_ID="$1"
NS="ue${UE_ID}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/ue${UE_ID}_grc.conf")"

# Load binary paths from root .env if it exists
if [ -f "${ROOT_DIR}/.env" ]; then
  source "${ROOT_DIR}/.env"
fi

SRSUE="${SRSUE:-srsue}"
# A locally compiled srsUE loads its RF plugins from the build tree. sudo
# clears LD_LIBRARY_PATH, so pass this path explicitly at execution time.
SRSUE_BUILD_DIR="$(realpath "$(dirname "${SRSUE}")/../.." 2>/dev/null || true)"
SRSUE_RF_LIB_DIR="${SRSUE_BUILD_DIR}/lib/src/phy/rf"
if [[ ! -d "${SRSUE_RF_LIB_DIR}" ]]; then
  SRSUE_RF_LIB_DIR=""
fi

# Start background routing helper to configure default route inside netns
# once the tun_srsue virtual interface is created by srsue.
(
  echo "  [Routing Helper] Waiting for tun_srsue interface inside netns '${NS}'..."
  for i in {1..30}; do
    if sudo ip netns exec "${NS}" ip link show tun_srsue &>/dev/null; then
      echo "  [Routing Helper] tun_srsue interface detected! Configuring routing..."
      # Add default route inside netns
      sudo ip netns exec "${NS}" ip route replace default via 10.45.1.1 dev tun_srsue 2>/dev/null || true
      # Add host route on the main namespace
      sudo ip route replace 10.45.0.0/16 via 10.53.1.2 2>/dev/null || true
      echo "  [Routing Helper] Routing configured successfully."
      break
    fi
    sleep 1
  done
) &

echo ""
echo "============================================================"
echo "  Starting srsUE — UE${UE_ID}"
echo "  Binary : ${SRSUE}"
echo "  Config : ${CONFIG}"
echo "  Netns  : ${NS}"
echo "============================================================"
echo ""

sudo env LD_LIBRARY_PATH="${SRSUE_RF_LIB_DIR}${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" "${SRSUE}" "${CONFIG}"
