#!/bin/bash
# =============================================================================
# run_experiment.sh — Automate real-UE experiment data capture for TFM
# =============================================================================
# Usage: ./run_experiment.sh <scenario_name> [duration_s] [bandwidth]
# E.g.:  ./run_experiment.sh less_than_1m 60 10M
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
RESULTS_DIR="$(realpath "${SCRIPT_DIR}/../results")"
CSV_PATH="${ROOT_DIR}/shared/ric/xApps/python/network_telemetry_log.csv"

SCENARIO="${1}"
DURATION="${2:-60}"
BW="${3:-10M}"
PORT=5201
GATEWAY_IP="10.53.1.1"

if [ -z "${SCENARIO}" ]; then
  echo "ERROR: Scenario name is required."
  echo "Usage: $0 <scenario_name> [duration_s] [bandwidth]"
  echo "Example: $0 less_than_1m 60 10M"
  exit 1
fi

SCENARIO_DIR="${RESULTS_DIR}/${SCENARIO}"
mkdir -p "${SCENARIO_DIR}"

echo ""
echo "============================================================"
echo "  TFM EXPERIMENT AUTOMATION"
echo "  Scenario  : ${SCENARIO}"
echo "  Duration  : ${DURATION}s"
echo "  Bandwidth : ${BW}"
echo "  Output Dir: ${SCENARIO_DIR}"
echo "============================================================"
echo ""

# Record line count of xApp telemetry before starting
if [ -f "${CSV_PATH}" ]; then
  LINES_BEFORE=$(wc -l < "${CSV_PATH}")
else
  LINES_BEFORE=0
fi

echo "--- STEP 1: Idle Telemetry Profiling (Duration: ${DURATION}s) ---"
echo "Please leave the phone idle in its position to capture baseline RSRP/TA..."
for ((i=DURATION; i>0; i--)); do
  printf "\r  Time remaining: %2ds " "$i"
  sleep 1
done
echo -e "\r  Idle profiling complete.                      "
echo ""

# 2. Downlink traffic test
echo "--- STEP 2: Downlink Traffic Test (Network -> UEs) ---"
# Detect UE IPs
echo "Detecting active UE IPs from Open5GS logs..."
RAW_IPS=$(docker logs open5gs_5gc 2>/dev/null | tr -d '\r' | grep -i "srsapn" | grep -oE "10\.45\.[0-9]+\.[0-9]+" | sort -u || true)
UE_IPS=()
for IP in ${RAW_IPS}; do
  UE_IPS+=("${IP}")
done

if [ ${#UE_IPS[@]} -eq 0 ]; then
  echo "WARNING: Could not auto-detect physical UE IPs from Open5GS logs."
  read -p "Enter Physical UE IPs manually (separated by space, e.g. 10.45.1.2 10.45.1.5): " -a UE_IPS
fi

echo "  Target UE IPs: ${UE_IPS[*]}"
echo "  INSTRUCTIONS FOR PHONES:"
PORT_IDX=0
for IP in "${UE_IPS[@]}"; do
  PORT=$((5200 + ++PORT_IDX))
  echo "    * Phone (${IP}): Start iperf3 in SERVER mode on port ${PORT}"
done
echo ""
read -p "  Press [ENTER] once all iperf3 servers are running on the phones..."
echo "  Running parallel downlink traffic tests..."
PORT_IDX=0
for IP in "${UE_IPS[@]}"; do
  PORT=$((5200 + ++PORT_IDX))
  iperf3 -c "${IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1 > "${SCENARIO_DIR}/iperf_dl_${IP}.log" 2>&1 &
done
wait
echo "  Downlink traffic tests complete. Logs saved as iperf_dl_<IP>.log"
echo ""

# 3. Uplink traffic test
echo "--- STEP 3: Uplink Traffic Test (UEs -> Network) ---"
echo "  INSTRUCTIONS FOR PHONES:"
PORT_IDX=0
for IP in "${UE_IPS[@]}"; do
  PORT=$((5200 + ++PORT_IDX))
  echo "    * Phone (${IP}): Stop server. Run as CLIENT targeting ${GATEWAY_IP}, port ${PORT}, UDP, bw ${BW}, duration ${DURATION}s."
done
echo ""
echo "  Starting parallel iperf3 servers on host..."
PORT_IDX=0
for IP in "${UE_IPS[@]}"; do
  PORT=$((5200 + ++PORT_IDX))
  timeout $((DURATION + 15)) iperf3 -s -p "${PORT}" --one-off > "${SCENARIO_DIR}/iperf_ul_${IP}.log" 2>&1 &
done
wait
echo "  Uplink traffic tests complete. Logs saved as iperf_ul_<IP>.log"
echo ""

# 4. Slice xApp Telemetry CSV
echo "--- STEP 4: Slicing xApp Telemetry Log ---"
if [ -f "${CSV_PATH}" ]; then
  LINES_AFTER=$(wc -l < "${CSV_PATH}")
  if [ "${LINES_AFTER}" -gt "${LINES_BEFORE}" ]; then
    # Create scenario CSV with headers
    head -n 1 "${CSV_PATH}" > "${SCENARIO_DIR}/xapp_telemetry.csv"
    # Append the new records
    tail -n +$((LINES_BEFORE + 1)) "${CSV_PATH}" >> "${SCENARIO_DIR}/xapp_telemetry.csv"
    echo "  Saved xApp telemetry slice ($((LINES_AFTER - LINES_BEFORE)) lines) to: results/${SCENARIO}/xapp_telemetry.csv"
  else
    echo "  WARNING: No new telemetry lines were written to ${CSV_PATH} during the test."
  fi
else
  echo "  WARNING: xApp telemetry log not found at ${CSV_PATH}."
fi

echo ""
echo "============================================================"
echo "  Experiment '${SCENARIO}' successfully completed!"
  echo "  Saved files:"
  echo "    - ${SCENARIO_DIR}/iperf_dl_<IP>.log (per UE)"
  echo "    - ${SCENARIO_DIR}/iperf_ul_<IP>.log (per UE)"
  echo "    - ${SCENARIO_DIR}/xapp_telemetry.csv"
  echo "============================================================"
echo ""
