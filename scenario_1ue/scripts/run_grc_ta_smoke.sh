#!/usr/bin/env bash
# Comprueba en menos de un minuto si un retardo externo produce un RAR TA no nulo.
set -Eeuo pipefail

if [[ ${EUID} -ne 0 ]]; then
  echo "Ejecute: sudo $0 [retardo_us_por_sentido]" >&2
  exit 1
fi

DELAY_US=${1:-5}
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_DIR=$(realpath "${SCRIPT_DIR}/../../..")
MAIN_DIR="${PROJECT_DIR}/MainProject"
RESULT_DIR="${MAIN_DIR}/scenario_1ue/results/grc_smoke"
SAMPLE_RATE=23040000
DELAY_SAMPLES=$(python3 -c "print(round(float('${DELAY_US}') * ${SAMPLE_RATE} / 1e6))")
EXPECTED_TA=$(python3 -c "print(round((2 * ${DELAY_SAMPLES} / ${SAMPLE_RATE}) / 520.833e-9))")
CU_BIN="${PROJECT_DIR}/srsRAN_Project_fork/build/apps/cu/srscu"
DU_BIN="${PROJECT_DIR}/srsRAN_Project_fork/build-ci/apps/du/srsdu"
UE_BIN="${PROJECT_DIR}/Primera_Parte_TFM_y_Practicas/srsRAN_4G/build-clean-zmq/srsue/src/srsue"
UE_RF_LIB_DIR="${PROJECT_DIR}/Primera_Parte_TFM_y_Practicas/srsRAN_4G/build-clean-zmq/lib/src/phy/rf"
UE_CFG="${MAIN_DIR}/scenario_1ue/config/ue1_grc_delay.conf"
EVENTS="${RESULT_DIR}/ta_events_${DELAY_US}us.csv"

mkdir -p "${RESULT_DIR}"
rm -f "${EVENTS}"
declare -a PIDS=()
preserve_internal_logs() {
  local src dst
  for src in /tmp/cu.log /tmp/du.log /tmp/ue1.log; do
    [[ -f ${src} ]] || continue
    dst="${RESULT_DIR}/$(basename "${src}" .log)_internal_${DELAY_US}us.log"
    cp "${src}" "${dst}"
    if [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
      chown "${SUDO_UID}:${SUDO_GID}" "${dst}"
    fi
  done
}
cleanup() {
  trap - EXIT INT TERM
  for pid in "${PIDS[@]:-}"; do kill -INT "${pid}" 2>/dev/null || true; done
  sleep 2
  for pid in "${PIDS[@]:-}"; do kill -TERM "${pid}" 2>/dev/null || true; done
  sleep 1
  for pid in "${PIDS[@]:-}"; do kill -KILL "${pid}" 2>/dev/null || true; done
  for pid in "${PIDS[@]:-}"; do wait "${pid}" 2>/dev/null || true; done
  preserve_internal_logs
}
trap cleanup EXIT INT TERM

wait_for_log() {
  local file=$1 pattern=$2 timeout=$3
  for ((i=0; i<timeout; i++)); do
    [[ -f ${file} ]] && grep -Eq "${pattern}" "${file}" && return 0
    sleep 1
  done
  echo "Tiempo agotado esperando '${pattern}' en ${file}" >&2
  return 1
}

command -v python3 >/dev/null
python3 -c 'import gnuradio'
for binary in "${CU_BIN}" "${DU_BIN}" "${UE_BIN}"; do
  if [[ ! -x ${binary} ]]; then
    echo "Binario ausente o no ejecutable: ${binary}" >&2
    exit 1
  fi
done
docker ps --format '{{.Names}}' | grep -qx open5gs_5gc || {
  echo "Open5GS no está activo." >&2
  exit 1
}
if ! ip netns list | grep -q '^ue1'; then ip netns add ue1; fi
ip route replace 10.45.0.0/16 via 10.53.1.2

python3 "${SCRIPT_DIR}/single_ue_grc_delay_broker.py" --delay-samples "${DELAY_SAMPLES}" \
  >"${RESULT_DIR}/broker_${DELAY_US}us.log" 2>&1 &
BROKER_PID=$!
PIDS+=("${BROKER_PID}")
sleep 2
if ! kill -0 "${BROKER_PID}" 2>/dev/null; then
  echo "El broker GNU Radio no pudo iniciar. Últimas líneas:" >&2
  tail -n 20 "${RESULT_DIR}/broker_${DELAY_US}us.log" >&2
  exit 1
fi

truncate -s 0 /tmp/cu.log
"${CU_BIN}" -c "${MAIN_DIR}/shared/config/srscu.yaml" \
  >"${RESULT_DIR}/cu_${DELAY_US}us.log" 2>&1 &
PIDS+=("$!")
wait_for_log /tmp/cu.log 'AMF|N2|NG Setup' 45

truncate -s 0 /tmp/du.log
SRSRAN_TA_EVENTS_FILE="${EVENTS}" "${DU_BIN}" \
  -c "${MAIN_DIR}/scenario_1ue/config/srsdu.yaml" \
  >"${RESULT_DIR}/du_${DELAY_US}us.log" 2>&1 &
PIDS+=("$!")
wait_for_log /tmp/du.log 'F1 Setup|F1AP' 45

truncate -s 0 /tmp/ue1.log
LD_LIBRARY_PATH="${UE_RF_LIB_DIR}${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" \
  "${UE_BIN}" "${UE_CFG}" >"${RESULT_DIR}/ue_${DELAY_US}us.log" 2>&1 &
UE_PID=$!
PIDS+=("${UE_PID}")
sleep 3
if ! kill -0 "${UE_PID}" 2>/dev/null; then
  echo "srsue terminó antes de completar el acceso. Últimas líneas:" >&2
  tail -n 20 "${RESULT_DIR}/ue_${DELAY_US}us.log" >&2
  exit 1
fi
wait_for_log "${EVENTS}" 'RAR_REGISTER' 45

RAR_TA=$(awk -F, '$3=="RAR_REGISTER" {print $4; exit}' "${EVENTS}")
TA_ERROR=$((RAR_TA - EXPECTED_TA))
TA_ERROR=${TA_ERROR#-}
if ((TA_ERROR <= 1)); then
  RESULTADO=CONCLUYENTE
else
  RESULTADO=NO_CONCLUYENTE
fi

# Preserve detailed logs before a later run overwrites /tmp/*.log.
preserve_internal_logs
{
  echo "retardo_por_sentido_us=${DELAY_US}"
  echo "retardo_muestras_por_sentido=${DELAY_SAMPLES}"
  echo "ta_cmd_teorico_aprox=${EXPECTED_TA}"
  echo "ta_cmd_rar=${RAR_TA}"
  echo "error_absoluto_escalones=${TA_ERROR}"
  echo "resultado=${RESULTADO}"
} | tee "${RESULT_DIR}/result_${DELAY_US}us.txt"

if [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
  chown -R "${SUDO_UID}:${SUDO_GID}" "${RESULT_DIR}"
fi
[[ ${RESULTADO} == CONCLUYENTE ]]
