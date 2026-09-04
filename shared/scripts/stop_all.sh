#!/bin/bash
# =============================================================================
# stop_all.sh — Detiene todos los componentes de MainProject.
# =============================================================================
# Detiene primero los procesos radio locales y después los servicios Docker.
# Los espacios de nombres de red de los UE se conservan deliberadamente.
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RIC_DIR="$(realpath "${SCRIPT_DIR}/../ric")"
OPEN5GS_DIR="$(realpath "${SCRIPT_DIR}/../open5gs")"

echo ""
echo "============================================================"
echo "  Deteniendo los componentes de MainProject..."
echo "============================================================"

echo ""
echo "  [1/3] Procesos radio locales"
for process in srscu srscucp srscuup srsdu srsue; do
  if sudo pkill -x "${process}" 2>/dev/null; then
    echo "       ${process} detenido"
  else
    echo "       ${process} no estaba activo"
  fi
done
sudo pkill -f '[r]f_broker.py|[s]ingle_ue_grc_delay_broker.py' 2>/dev/null || true

echo ""
echo "  [2/3] Near-RT RIC"
if (cd "${RIC_DIR}" && docker compose down); then
  echo "       RIC detenido"
else
  echo "       Docker devolvió un error al bajar el RIC; se detienen contenedores remanentes."
  docker ps -q --filter 'name=^/ric_' | xargs -r docker stop >/dev/null || true
fi

echo ""
echo "  [3/3] Núcleo Open5GS"
if (cd "${OPEN5GS_DIR}" && SUBSCRIBER_CSV="${OPEN5GS_DIR}/../../scenario_1ue/subscribers.example.csv" docker compose down); then
  echo "       Open5GS detenido"
else
  echo "       Docker devolvió un error al bajar Open5GS; se detienen contenedores remanentes."
  docker ps -q --filter 'name=^/open5gs_' | xargs -r docker stop >/dev/null || true
fi

echo ""
echo "  Los espacios de nombres ue1, ue2 y ue3 se conservan."
echo "  Para eliminar uno: sudo ip netns del ue1"
