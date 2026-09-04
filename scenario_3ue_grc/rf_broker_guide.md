# Campaña multiusuario con GNU Radio

Esta guía describe la configuración reproducible de la campaña con tres terminales emulados. Su finalidad es contrastar la telemetría por usuario cuando cada rama radio recibe un **retardo digital controlado**. No representa tres ubicaciones físicas ni pretende medir RSRP o atenuación de propagación.

## Canal virtual

La DU entrega un flujo I/Q descendente al broker por `tcp://127.0.0.2:2000`. El broker crea una rama por terminal y la publica en los siguientes extremos: UE1 en `127.0.0.3:2000`, UE2 en `127.0.0.4:2000` y UE3 en `127.0.0.5:2000`. En sentido ascendente recibe los tres flujos por los puertos `2001`, aplica el retardo de cada rama, los suma muestra a muestra y entrega el resultado a la entrada de la DU en `127.0.0.2:2001`.

Las ganancias se fijan en 1.0 en los dos sentidos. Por tanto, el único estímulo introducido por el broker es el retardo.

| Terminal | Retardo por sentido | Retardo nominal de ida y vuelta | Referencia TA nominal* |
|---|---:|---:|---:|
| UE1 | 58 muestras = 2.517 us | 5.035 us | 10 escalones |
| UE2 | 115 muestras = 4.991 us | 9.983 us | 19 escalones |
| UE3 | 173 muestras = 7.509 us | 15.017 us | 29 escalones |

\*Referencia calculada como retardo de ida y vuelta dividido por 520.833 ns y redondeada. El valor observado procede de la estimación PRACH y puede diferir por cuantización; debe registrarse y no sustituirse por esta referencia.

## Identidad y red de los terminales

| Terminal | IMSI | Espacio de nombres | Extremos ZMQ |
|---|---|---|---|
| UE1 | 001010123456780 | `ue1` | `127.0.0.3:2000/2001` |
| UE2 | 001010123456781 | `ue2` | `127.0.0.4:2000/2001` |
| UE3 | 001010123456782 | `ue3` | `127.0.0.5:2000/2001` |

## Secuencia manual

1. Detener el escenario anterior mediante `shared/scripts/stop_all.sh`.
2. Arrancar Open5GS con `scenario_3ue_grc/config/subscribers_grc.csv` y arrancar el Near-RT RIC.
3. Iniciar CU, el broker `scripts/rf_broker.py`, la DU con `scripts/05_start_du_grc.sh` y los espacios de nombres mediante `scripts/06_setup_netns_multi.sh`.
4. Iniciar `scripts/07_start_ue.sh 1`, `2` y `3` en tres terminales.
5. Cuando la DU confirme la asociación E2, iniciar la xApp con `scripts/08_start_xapp_multiue.sh`.
6. Tras ver los tres UEs conectados, ejecutar `shared/scripts/traffic/iperf_dl.sh ue1 60 10M`, `ue2 60 10M` y `ue3 60 10M`, preferiblemente en tres terminales distintos. Conservar la salida y la captura de la xApp.

La carpeta `scenario_3ue_grc/results/` conserva las salidas de la campaña local y está excluida del repositorio de referencia.
