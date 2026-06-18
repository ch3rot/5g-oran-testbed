#!/bin/bash
# =============================================================================
# 01_start_core.sh — Start Open5GS 5G Core
# =============================================================================
# Usage: ./01_start_core.sh <path/to/subscribers.csv> [config_name_or_path]
#
# The subscribers.csv is mounted into the container and loaded into MongoDB
# automatically. No manual WebUI registration needed.
#
# Config options:
#   - virtual / default: uses config/open5gs-5gc.yml (MCC 001/MNC 01)
#   - usrp: uses config/open5gs-5gc-usrp.yml (MCC 214/MNC 05)
#   - path/to/file: uses specified custom configuration file
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPEN5GS_DIR="$(realpath "${SCRIPT_DIR}/../open5gs")"

CSV="${1}"
if [ -z "${CSV}" ]; then
  echo "ERROR: Subscriber CSV not specified."
  echo "Usage: $0 <path/to/subscribers.csv> [config_name_or_path]"
  exit 1
fi

SUBSCRIBER_CSV="$(realpath "${CSV}")"

if [ ! -f "${SUBSCRIBER_CSV}" ]; then
  echo "ERROR: File not found: ${SUBSCRIBER_CSV}"
  exit 1
fi

CONFIG_PARAM="${2:-virtual}"

if [ "${CONFIG_PARAM}" = "virtual" ] || [ "${CONFIG_PARAM}" = "default" ]; then
  OPEN5GS_CONFIG_FILE="${OPEN5GS_DIR}/config/open5gs-5gc.yml"
elif [ "${CONFIG_PARAM}" = "usrp" ]; then
  OPEN5GS_CONFIG_FILE="${OPEN5GS_DIR}/config/open5gs-5gc-usrp.yml"
elif [ -f "${CONFIG_PARAM}" ]; then
  OPEN5GS_CONFIG_FILE="$(realpath "${CONFIG_PARAM}")"
elif [ -f "${OPEN5GS_DIR}/config/${CONFIG_PARAM}" ]; then
  OPEN5GS_CONFIG_FILE="${OPEN5GS_DIR}/config/${CONFIG_PARAM}"
else
  echo "ERROR: Invalid configuration parameter: '${CONFIG_PARAM}'"
  echo "Must be 'virtual', 'usrp', a filename in shared/open5gs/config/, or a valid file path."
  exit 1
fi

if [ ! -f "${OPEN5GS_CONFIG_FILE}" ]; then
  echo "ERROR: Configuration file not found: ${OPEN5GS_CONFIG_FILE}"
  exit 1
fi

echo ""
echo "============================================================"
echo "  [01] Starting Open5GS 5G Core"
echo "  Subscribers:   ${SUBSCRIBER_CSV}"
echo "  Configuration: ${OPEN5GS_CONFIG_FILE}"
echo "============================================================"

cd "${OPEN5GS_DIR}"
SUBSCRIBER_CSV="${SUBSCRIBER_CSV}" OPEN5GS_CONFIG="${OPEN5GS_CONFIG_FILE}" docker compose up -d --build

echo ""
echo "  Open5GS is starting..."
echo "  WebUI: http://localhost:9999  (admin / 1423)"
echo "  AMF NGAP will be available at 10.53.1.2:38412"
echo ""
echo "  Wait for healthcheck to pass before starting RIC/RAN."
echo "  Check status: docker compose -f ${OPEN5GS_DIR}/docker-compose.yml ps"
