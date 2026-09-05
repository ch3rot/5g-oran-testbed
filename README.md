# MainProject — banco de pruebas 5G O-RAN

Repositorio de referencia del banco de pruebas usado en el trabajo: un gNodeB
srsRAN Project desagregado (CU-CP, CU-UP y DU), el núcleo 5G Open5GS, el Near-RT
RIC de O-RAN Software Community y una xApp que recibe indicaciones E2SM-KPM.

El repositorio contiene **código, configuración, guías reproducibles y la
evidencia mínima utilizada en el trabajo**. Las credenciales, las cachés y las
salidas generadas por nuevas ejecuciones permanecen excluidas.

## Escenarios incluidos

| Directorio | Finalidad | Interfaz radio |
|---|---|---|
| `scenario_1ue` | Acceso de un UE y validación controlada del Timing Advance (TA). | ZeroMQ; GNU Radio solo en la validación de TA. |
| `scenario_3ue_grc` | Configuración experimental para tres UEs; requiere validar el transporte I/Q antes de usarla como campaña reproducible. | Broker GNU Radio sobre ZeroMQ. |
| `scenario_usrp` | Maqueta con terminal comercial y USRP B210. | Radiofrecuencia. |

La xApp pide el informe E2SM-KPM Style 4 al nodo DU y procesa, cuando la DU
emite una indicación, la potencia PUSCH estimada, el caudal DL, el número de UE
y `MNC.UE-TimingAdvance`. Este último se expone en nanosegundos por el fork de
srsRAN incluido como referencia aparte.

## Preparación local

1. Instale Docker Compose, GNU Radio (solo para los escenarios con broker),
   srsRAN Project, srsRAN 4G con soporte ZeroMQ y las dependencias Python de la xApp.
2. Copie `.env.example` a `.env` y defina `SRSCU`, `SRSDU` y `SRSUE` si los binarios
   no están instalados en el `PATH`.
3. Cree los CSV locales de abonados desde sus plantillas. Los valores del CSV deben
   coincidir con la sección `[usim]` de cada fichero de UE:

```bash
cp scenario_1ue/subscribers.example.csv scenario_1ue/subscribers.csv
cp scenario_3ue_grc/config/subscribers_grc.example.csv scenario_3ue_grc/config/subscribers_grc.csv
cp scenario_usrp/config/subscribers.example.csv scenario_usrp/config/subscribers.csv
```

## Arranque manual: escenario de un UE

Use una terminal por componente. Esta secuencia permite fotografiar las ventanas
y conservar los mensajes de cada capa.

| Terminal | Orden | Comando | Mensaje que conviene esperar |
|---|---:|---|---|
| A | 1 | `shared/scripts/01_start_core.sh scenario_1ue/subscribers.csv virtual` | contenedor `open5gs_5gc` saludable |
| B | 2 | `shared/scripts/02_start_ric.sh` | todos los contenedores RIC en ejecución |
| C | 3 | `shared/scripts/03_start_cu.sh` | conexión NGAP/N2 con el AMF |
| D | 4 | `scenario_1ue/scripts/05_start_du.sh` | configuración F1 y E2 completada |
| E | 5 | `scenario_1ue/scripts/06_setup_netns.sh` | espacio de nombres `ue1` creado o existente |
| F | 6 | `scenario_1ue/scripts/08_start_xapp.sh` | suscripción E2SM-KPM aceptada |
| G | 7 | `scenario_1ue/scripts/07_start_ue1.sh` | acceso aleatorio y conexión RRC/NAS |

El núcleo y el RIC se ejecutan en segundo plano. Para observar sus registros en
terminales adicionales se puede usar:

```bash
docker logs -f open5gs_5gc
docker logs -f ric_e2term
docker logs -f ric_submgr
```

La xApp genera una fila únicamente cuando recibe una indicación KPM de la DU; la
periodicidad solicitada no garantiza una fila en cada intervalo. Para producir
tráfico de bajada tras el registro del UE:

```bash
shared/scripts/traffic/iperf_dl.sh ue1 60 10M
```

Los cuatro sitios más útiles para una captura son: el establecimiento N2 en la
CU, el establecimiento F1/E2 en la DU, el acceso RACH/RRC en el UE y la
confirmación de suscripción o una indicación en la xApp. Las nuevas ejecuciones
se guardan localmente bajo `scenario_*/results/`; solo se versiona la selección
indicada más adelante.

## Validación controlada de TA

No ejecute esta campaña mientras el escenario manual esté activo. Con Open5GS y
el RIC ya levantados, el script crea un canal de GNU Radio con un retardo simétrico
por sentido, arranca CU, DU y UE, y conserva sus resultados en un directorio local
ignorado por Git:

```bash
sudo scenario_1ue/scripts/run_grc_ta_campaign.sh
```

Los puntos son 0, 2,5 y 5 µs de retardo por sentido. El script compara el comando
TA observado en el RAR con el valor cuantizado a partir de las muestras realmente
insertadas y declara el resultado concluyente cuando la diferencia no supera un
escalón. Consulte `scenario_1ue/README.md` para la topología del broker.

## Otros escenarios

- `scenario_3ue_grc/README.md` documenta el estado experimental del broker de
  tres UE y las condiciones pendientes de validación.
- `scenario_usrp/README.md` describe los pasos para la USRP B210 y un terminal
  comercial.
- `MCP/README.md` documenta el servidor MCP y sus pruebas unitarias.

## Evidencia conservada

- `scenario_1ue/results/validated/zmq_direct/` contiene la telemetría de la
  integración directa con un UE.
- `scenario_1ue/results/validated/ta_controlled/` contiene el resumen, los
  eventos RAR y los registros de DU de la validación con retardos controlados.
- `scenario_usrp/results/` contiene los CSV de telemetría y las salidas de
  `iperf3` de las cuatro posiciones de la campaña con USRP B210.

Los demás registros de diagnóstico y los resultados de intentos incompletos no
forman parte del repositorio.

## Detención

```bash
shared/scripts/stop_all.sh
```

El script detiene procesos srsRAN, brokers GNU Radio y servicios Docker. Conserva
los espacios de nombres de red para la siguiente ejecución.
