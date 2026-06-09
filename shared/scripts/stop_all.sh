#!/bin/bash
# =============================================================================
# stop_all.sh — Stop all MainProject components
# =============================================================================
# Stops in reverse order: xApp → UE → DU → CU-UP → CU-CP → RIC → Core
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RIC_DIR="$(realpath "${SCRIPT_DIR}/../ric")"
OPEN5GS_DIR="$(realpath "${SCRIPT_DIR}/../open5gs")"

echo ""
echo "============================================================"
echo "  Stopping all MainProject components..."
echo "============================================================"

echo ""
echo "  [1/4] Killing srsRAN processes..."
sudo pkill -f srscucp  2>/dev/null && echo "       srscucp stopped" || echo "       srscucp not running"
sudo pkill -f srscuup  2>/dev/null && echo "       srscuup stopped" || echo "       srscuup not running"
sudo pkill -f srsdu    2>/dev/null && echo "       srsdu stopped"   || echo "       srsdu not running"
sudo pkill -f srsue    2>/dev/null && echo "       srsue stopped"   || echo "       srsue not running"

echo ""
echo "  [2/4] Stopping Near-RT RIC..."
cd "${RIC_DIR}" && docker compose down && echo "       RIC stopped"

echo ""
echo "  [3/4] Stopping Open5GS core..."
cd "${OPEN5GS_DIR}" && SUBSCRIBER_CSV=../scenario_3ue_grc/config/subscribers_grc.csv docker compose down && echo "       Open5GS stopped"

echo ""
echo "  [4/4] Done."
echo "  NOTE: Network namespaces (ue1, ue2, ...) are preserved."
echo "  To remove them: sudo ip netns del ue1"
