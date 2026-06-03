#!/bin/bash
# =============================================================================
# iperf_ul.sh — Uplink traffic test (UE → network)
# =============================================================================
# Starts an iperf3 server on the host, then runs the client inside the UE
# network namespace. This simulates an upload from the UE to the network.
#
# Usage: ./iperf_ul.sh [netns] [duration_s] [bandwidth]
#   netns      : UE network namespace name (default: ue1)
#   duration_s : test duration in seconds  (default: 60)
#   bandwidth  : target bandwidth          (default: 10M)
#
# Example:
#   ./iperf_ul.sh ue1 30 5M
# =============================================================================

NETNS="${1:-ue1}"
DURATION="${2:-60}"
BW="${3:-10M}"
PORT=5201

# UPF/gateway IP — the UE sends traffic toward the core network gateway
GATEWAY_IP="10.45.1.1"

echo ""
echo "============================================================"
echo "  iPerf3 UL test — ${NETNS} → host"
echo "  Duration: ${DURATION}s  |  Bandwidth: ${BW}"
echo "============================================================"
echo "  Gateway IP (UPF): ${GATEWAY_IP}"
echo ""

# Start iperf3 server on the host (single run)
echo "  Starting iperf3 server on host (port ${PORT})..."
iperf3 -s -p "${PORT}" --one-off &
SERVER_PID=$!
sleep 1

# Run iperf3 client inside the UE netns (UL: UE sends to host)
echo "  Starting iperf3 client inside '${NETNS}' (UL)..."
echo "  --- $(date) ---"
sudo ip netns exec "${NETNS}" \
  iperf3 -c "${GATEWAY_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1

wait "${SERVER_PID}" 2>/dev/null
echo ""
echo "  UL test complete."
