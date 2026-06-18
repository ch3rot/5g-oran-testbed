#!/bin/bash
# =============================================================================
# iperf_dl.sh — Downlink traffic test for USRP scenario (Network → UE)
# =============================================================================
# Supports both:
#   1. Commercial Physical UEs (auto-detects IP from Open5GS docker logs)
#   2. Software UEs in network namespace (ue1)
# =============================================================================

DURATION="${1:-60}"
BW="${2:-10M}"
PORT=5201

echo "============================================================"
echo "  iPerf3 Downlink Test (Network -> UE)"
echo "  Duration: ${DURATION}s  |  Bandwidth: ${BW}"
echo "============================================================"
echo ""

# 1. Check if a software UE namespace exists and is active (has tun_srsue)
if sudo ip netns list | grep -q "ue1" && sudo ip netns exec ue1 ip link show tun_srsue &>/dev/null; then
  echo "[Mode: Software UE (Namespace)]"
  UE_IP=$(sudo ip netns exec ue1 ip addr show tun_srsue | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)
  echo "  Detected software UE IP inside netns: ${UE_IP}"
  echo "  Starting iperf3 server inside 'ue1' namespace..."
  sudo ip netns exec ue1 iperf3 -s -p "${PORT}" --one-off &
  SERVER_PID=$!
  sleep 1
  
  echo "  Starting client on host..."
  iperf3 -c "${UE_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1
  wait "${SERVER_PID}" 2>/dev/null

# 2. Otherwise, assume commercial physical UEs connected to USRP
else
  echo "[Mode: Commercial Physical UE]"
  # Extract the last assigned IP for APN 'srsapn' from Open5GS logs matching the 10.45.x.y subnet
  UE_IP=$(docker logs open5gs_5gc 2>/dev/null | tr -d '\r' | grep -i "srsapn" | grep -oE "10\.45\.[0-9]+\.[0-9]+" | tail -n 1)


  if [ -z "${UE_IP}" ]; then
    echo "ERROR: Could not detect any active UE IP in Open5GS logs."
    echo "       Please make sure your phone is attached to the gNB (registered on PLMN 21405)."
    exit 1
  fi

  echo "  Detected Physical UE IP: ${UE_IP}"
  echo ""
  echo "  IMPORTANT PREREQUISITE:"
  echo "    Please open an iperf3 app on your phone (e.g. Magic iPerf) and start it in"
  echo "    SERVER mode on port ${PORT}."
  echo ""
  read -p "  Press [ENTER] once the iperf3 server is running on the phone to start downlink traffic..."
  echo ""
  echo "  Sending downlink UDP traffic from host to phone (${UE_IP})..."
  iperf3 -c "${UE_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1
fi

echo ""
echo "  Downlink traffic test complete."
