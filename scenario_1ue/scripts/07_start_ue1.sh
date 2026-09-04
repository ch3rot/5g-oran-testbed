#!/bin/bash
# =============================================================================
# 07_start_ue1.sh — Start srsUE (UE1)
# =============================================================================
# Prerequisites:
#   - Network namespace ue1 exists (06_setup_netns.sh)
#   - DU is running and ZMQ ports are open (05_start_du.sh)
#
# The UE connects via ZMQ to the DU.
# Successful attach shows:
#   "PDU Session Establishment successful. IP: 10.45.1.2"
#   "RRC NR reconfiguration successful."
#
# After attach, add the host route to reach the UE subnet:
#   sudo ip ro add 10.45.0.0/16 via 10.53.1.2
# And the default route inside the netns:
#   sudo ip netns exec ue1 ip route add default via 10.45.1.1 dev tun_srsue
# (These are printed as reminders after launch.)
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
CONFIG_INPUT="${1:-${SCRIPT_DIR}/../config/ue1.conf}"
CONFIG="$(realpath "${CONFIG_INPUT}")"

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
NS="ue1"

# Start background routing helper to configure default route inside netns 
# once the tun_srsue virtual interface is created by srsue.
(
  echo "  [Routing Helper] Waiting for tun_srsue interface inside netns '${NS}'..."
  for i in {1..30}; do
    if sudo ip netns exec "${NS}" ip link show tun_srsue &>/dev/null; then
      echo "  [Routing Helper] tun_srsue interface detected! Configuring routing..."
      # Add default route inside netns
      sudo ip netns exec "${NS}" ip route replace default via 10.45.1.1 dev tun_srsue 2>/dev/null || true
      # Redundancy: Add host route just in case
      sudo ip route replace 10.45.0.0/16 via 10.53.1.2 2>/dev/null || true
      echo "  [Routing Helper] Routing configured successfully."
      break
    fi
    sleep 1
  done
) &

echo ""
echo "============================================================"
echo "  [07] Starting srsUE — UE1"
echo "  Binary : ${SRSUE}"
echo "  Config : ${CONFIG}"
echo "  Netns  : ${NS}"
echo "============================================================"
echo ""

sudo env LD_LIBRARY_PATH="${SRSUE_RF_LIB_DIR}${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" "${SRSUE}" "${CONFIG}"
