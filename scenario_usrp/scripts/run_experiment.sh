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
echo "--- STEP 2: Downlink Traffic Test (Network -> UE) ---"
# Detect UE IP
UE_IP=$(docker logs open5gs_5gc 2>/dev/null | tr -d '\r' | grep -i "srsapn" | grep -oE "10\.45\.[0-9]+\.[0-9]+" | tail -n 1 || true)
if [ -z "${UE_IP}" ]; then
  echo "WARNING: Could not auto-detect physical UE IP from Open5GS logs."
  echo "         Please verify the UE is attached."
  read -p "Enter Physical UE IP manually (e.g. 10.45.1.3): " UE_IP
fi

echo "  Target UE IP: ${UE_IP}"
echo "  INSTRUCTIONS FOR PHONE:"
echo "    1. Open iperf3 app on the phone."
echo "    2. Start it in SERVER mode on port ${PORT}."
echo ""
read -p "  Press [ENTER] once the iperf3 server is running on the phone..."
echo "  Running downlink traffic test. Logging to results..."
iperf3 -c "${UE_IP}" -p "${PORT}" -t "${DURATION}" -u -b "${BW}" -i 1 > "${SCENARIO_DIR}/iperf_dl.log" 2>&1 || {
  echo "  WARNING: Downlink iperf encountered errors. Check iperf_dl.log"
}
echo "  Downlink traffic test complete."
echo ""

# 3. Uplink traffic test
echo "--- STEP 3: Uplink Traffic Test (UE -> Network) ---"
echo "  INSTRUCTIONS FOR PHONE:"
echo "    1. Stop the server mode on the phone."
echo "    2. Set target address to: ${GATEWAY_IP}"
echo "    3. Set port to: ${PORT}"
echo "    4. Configure as CLIENT, protocol UDP, bandwidth ${BW}, duration ${DURATION}s."
echo "    5. Start the test on the phone."
echo ""
echo "  Starting iperf3 server on host. Waiting for phone to connect..."
timeout $((DURATION + 10)) iperf3 -s -p "${PORT}" --one-off > "${SCENARIO_DIR}/iperf_ul.log" 2>&1 || {
  echo "  WARNING: Uplink iperf server timed out or encountered errors. Check iperf_ul.log"
}
echo "  Uplink traffic test complete."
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
echo "    - ${SCENARIO_DIR}/iperf_dl.log"
echo "    - ${SCENARIO_DIR}/iperf_ul.log"
echo "    - ${SCENARIO_DIR}/xapp_telemetry.csv"
echo "============================================================"
echo ""
