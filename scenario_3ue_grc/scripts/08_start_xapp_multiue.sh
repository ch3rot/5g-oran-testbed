#!/bin/bash
# Inicia la xApp para la campaña de tres UEs con retardos controlados.
# Debe ejecutarse una vez que la DU haya completado su asociación E2 con el RIC.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(realpath "${SCRIPT_DIR}/../..")"
RIC_DIR="${ROOT_DIR}/shared/ric"
RESULTS_DIR="${ROOT_DIR}/scenario_3ue_grc/results"

E2_NODE_ID="${E2_NODE_ID:-gnbd_001_001_00019b_0}"
REPORT_PERIOD="${REPORT_PERIOD:-1000}"
GRANUL_PERIOD="${GRANUL_PERIOD:-1000}"
CSV_OUTPUT="${CSV_OUTPUT:-/opt/results/scenario_3ue/multiue_pusch_power.csv}"

mkdir -p "${RESULTS_DIR}"
printf '\n============================================================\n'
printf '  xApp de telemetría — campaña de tres UEs\n'
printf '  Nodo E2  : %s\n' "${E2_NODE_ID}"
printf '  Periodo  : %s ms\n' "${REPORT_PERIOD}"
printf '  CSV      : %s\n' "${CSV_OUTPUT}"
printf '============================================================\n\n'

cd "${RIC_DIR}"
docker compose exec python_xapp_runner ./network_monitor_xapp.py \
  --e2_node_id "${E2_NODE_ID}" \
  --report_period "${REPORT_PERIOD}" \
  --granul_period "${GRANUL_PERIOD}" \
  --csv_output "${CSV_OUTPUT}"
