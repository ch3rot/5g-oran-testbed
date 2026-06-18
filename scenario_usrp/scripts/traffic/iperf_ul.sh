#!/bin/bash
# =============================================================================
# iperf_ul.sh — Uplink traffic test for USRP scenario (UE → Network)
# =============================================================================
# Supports both:
#   1. Commercial Physical UEs (provides host gateway IP to target)
#   2. Software UEs in network namespace (ue1)
# =============================================================================

DURATION="${1:-60}"
BW="${2:-10M}"
PORT=5201
GATEWAY_IP="10.53.1.1" # Host IP on Docker ran_network bridge

echo "============================================================"
echo "  iPerf3 Uplink Test (UE -> Network)"
echo "  Duration: ${DURATION}s  |  Bandwidth: ${BW}"
echo "============================================================"
echo ""

# 1. Check if a software UE namespace exists and is active (has tun_srsue)
if sudo ip netns list | grep -q "ue1" && sudo ip netns exec ue1 ip link show tun_srsue &>/dev/null; then
  echo "[Mode: Software UE (Namespace)]"
  echo "  Starting iperf3 server on host (port ${PORT})..."
  iperf3 -s -p "${PORT}" --one-off &
  SERVER_PID=$!
  sleep 1
  
  echo "  Starting client inside 'ue1' namespace (Uplink)..."
  sudo ip netns exec ue1 iperf3 -c "${GATEWAY_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1
  wait "${SERVER_PID}" 2>/dev/null

# 2. Otherwise, assume commercial physical UEs connected to USRP
else
  echo "[Mode: Commercial Physical UE]"
  echo "  Starting iperf3 server on host (port ${PORT}, IP ${GATEWAY_IP})..."
  echo "  Keep this terminal open, server will run for ${DURATION}s..."
  echo ""
  echo "  INSTRUCTIONS FOR PHONE:"
  echo "    1. Open an iperf3 app on your phone (e.g. Magic iPerf)."
  echo "    2. Set the target address to: ${GATEWAY_IP}"
  echo "    3. Set the port to: ${PORT}"
  echo "    4. Configure it as CLIENT, protocol UDP, bandwidth ${BW}."
  echo "    5. Start the test on the phone."
  echo ""
  
  # Run iperf server on host, using timeout to limit execution duration
  timeout $((DURATION + 5)) iperf3 -s -p "${PORT}" --one-off

fi

echo ""
echo "  Uplink traffic test complete."
