#!/bin/bash
# =============================================================================
# 01_start_core.sh — Start Open5GS 5G Core
# =============================================================================
# Usage: ./01_start_core.sh <path/to/subscribers.csv>
#
# The subscribers.csv is mounted into the container and loaded into MongoDB
# automatically. No manual WebUI registration needed.
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPEN5GS_DIR="$(realpath "${SCRIPT_DIR}/../open5gs")"

CSV="${1}"
if [ -z "${CSV}" ]; then
  echo "ERROR: Subscriber CSV not specified."
  echo "Usage: $0 <path/to/subscribers.csv>"
  exit 1
fi

SUBSCRIBER_CSV="$(realpath "${CSV}")"

if [ ! -f "${SUBSCRIBER_CSV}" ]; then
  echo "ERROR: File not found: ${SUBSCRIBER_CSV}"
  exit 1
fi

echo ""
echo "============================================================"
echo "  [01] Starting Open5GS 5G Core"
echo "  Subscribers: ${SUBSCRIBER_CSV}"
echo "============================================================"

cd "${OPEN5GS_DIR}"
SUBSCRIBER_CSV="${SUBSCRIBER_CSV}" docker compose up -d --build

echo ""
echo "  Open5GS is starting..."
echo "  WebUI: http://localhost:9999  (admin / 1423)"
echo "  AMF NGAP will be available at 10.53.1.2:38412"
echo ""
echo "  Wait for healthcheck to pass before starting RIC/RAN."
echo "  Check status: docker compose -f ${OPEN5GS_DIR}/docker-compose.yml ps"
