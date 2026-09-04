#!/usr/bin/env bash
# Ejecuta los puntos adicionales mínimos y crea una tabla consolidada.
set -Eeuo pipefail

if [[ ${EUID} -ne 0 ]]; then
  echo "Ejecute: sudo $0 [retardos_us...]" >&2
  exit 1
fi

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_DIR=$(realpath "${SCRIPT_DIR}/../../..")
RESULT_DIR="${PROJECT_DIR}/MainProject/scenario_1ue/results/grc_smoke"
if (($#)); then
  DELAYS=("$@")
else
  DELAYS=(0 2.5 5)
fi
FAILURES=0

for index in "${!DELAYS[@]}"; do
  delay=${DELAYS[$index]}
  echo "=== Validación con ${delay} µs por sentido ==="
  if ! "${SCRIPT_DIR}/run_grc_ta_smoke.sh" "${delay}"; then
    FAILURES=$((FAILURES + 1))
  fi
  if ((index + 1 < ${#DELAYS[@]})); then
    echo 'Esperando 5 s antes del siguiente punto...'
    sleep 5
  fi
done

SUMMARY="${RESULT_DIR}/campaign_summary.csv"
echo 'delay_per_direction_us,delay_samples,expected_ta,observed_ta,error_steps,result' > "${SUMMARY}"
for delay in 0 2.5 5; do
  result_file="${RESULT_DIR}/result_${delay}us.txt"
  [[ -f ${result_file} ]] || continue
  samples=$(awk -F= '$1=="retardo_muestras_por_sentido" {print $2}' "${result_file}")
  expected=$(awk -F= '$1=="ta_cmd_teorico_aprox" {print $2}' "${result_file}")
  observed=$(awk -F= '$1=="ta_cmd_rar" {print $2}' "${result_file}")
  error=$(awk -F= '$1=="error_absoluto_escalones" {print $2}' "${result_file}")
  result=$(awk -F= '$1=="resultado" {print $2}' "${result_file}")
  echo "${delay},${samples},${expected},${observed},${error},${result}" >> "${SUMMARY}"
done

if [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
  chown -R "${SUDO_UID}:${SUDO_GID}" "${RESULT_DIR}"
fi

cat "${SUMMARY}"
exit "${FAILURES}"
