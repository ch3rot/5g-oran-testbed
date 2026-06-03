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
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../../..")"
CONFIG="$(realpath "${SCRIPT_DIR}/../config/ue1.conf")"

source "${ROOT_DIR}/.env"

echo ""
echo "============================================================"
echo "  [07] Starting srsUE — UE1"
echo "  Binary : ${SRSUE}"
echo "  Config : ${CONFIG}"
echo "  Netns  : ue1"
echo "============================================================"
echo ""
echo "  After attach, run these once to enable traffic:"
echo "    sudo ip ro add 10.45.0.0/16 via 10.53.1.2"
echo "    sudo ip netns exec ue1 ip route add default via 10.45.1.1 dev tun_srsue"
echo ""

sudo "${SRSUE}" "${CONFIG}"
