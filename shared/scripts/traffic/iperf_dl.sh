#!/bin/bash
# =============================================================================
# iperf_dl.sh — Downlink traffic test (network → UE)
# =============================================================================
# Starts an iperf3 server inside the UE network namespace, then sends traffic
# from the host to the UE. This simulates a download from the network to the UE.
#
# Usage: ./iperf_dl.sh [netns] [duration_s] [bandwidth]
#   netns      : UE network namespace name (default: ue1)
#   duration_s : test duration in seconds  (default: 60)
#   bandwidth  : target bandwidth          (default: 10M)
#
# Example:
#   ./iperf_dl.sh ue1 30 20M
# =============================================================================

NETNS="${1:-ue1}"
DURATION="${2:-60}"
BW="${3:-10M}"
PORT=5201

echo ""
echo "============================================================"
echo "  iPerf3 DL test — host → ${NETNS}"
echo "  Duration: ${DURATION}s  |  Bandwidth: ${BW}"
echo "============================================================"

# Resolve UE IP from the tun interface inside the netns
UE_IP=$(sudo ip netns exec "${NETNS}" ip addr show tun_srsue 2>/dev/null \
        | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)

if [ -z "${UE_IP}" ]; then
  echo "ERROR: Could not resolve UE IP in netns '${NETNS}'."
  echo "       Make sure the UE is connected and tun_srsue is up."
  exit 1
fi

echo "  UE IP: ${UE_IP}"
echo ""

# Start iperf3 server inside the UE netns (single run: exits after one client)
echo "  Starting iperf3 server inside '${NETNS}'..."
sudo ip netns exec "${NETNS}" iperf3 -s -p "${PORT}" --one-off &
SERVER_PID=$!
sleep 1

# Run iperf3 client from the host (DL: host sends to UE)
echo "  Starting iperf3 client on host (DL)..."
echo "  --- $(date) ---"
iperf3 -c "${UE_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1

wait "${SERVER_PID}" 2>/dev/null
echo ""
echo "  DL test complete."
