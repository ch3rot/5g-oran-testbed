# Escenario 1 — un UE virtual y validación de Timing Advance

Este escenario conecta un srsUE a la DU de srsRAN mediante ZeroMQ. En el arranque
normal, los extremos radio son los de `ue1.conf` y `srsdu.yaml`; no se modela
propagación. Por ello sirve para comprobar la asociación, la conectividad con el
núcleo y la suscripción E2, pero no para inferir una distancia física.

## Métricas solicitadas por la xApp

La xApp solicita un informe E2SM-KPM Style 4 al nodo DU. Una indicación puede
contener por UE: potencia PUSCH estimada en la DU, volumen y caudal DL de RLC,
número de UE derivados y `MNC.UE-TimingAdvance`. La xApp no genera datos por sí
misma: solo registra una fila al recibir una indicación de la DU.

`MNC.UE-TimingAdvance` se publica en nanosegundos desde el fork de srsRAN. Es el
avance acumulado que comienza con el comando del RAR y se actualiza con las
correcciones MAC CE. No corresponde al error temporal residual de capa física.

## Canal controlado con GNU Radio

La validación de TA usa un broker externo porque el canal ZeroMQ directo no
introduce un retardo controlable por cada sentido. El flujo es:

```text
DU REQ source → Delay DL → UE REP sink
UE REQ source → Delay UL → DU REP sink
```

`single_ue_grc_delay_broker.py` implementa ese flujo. El bloque `Delay` recibe
un número entero de muestras; con `f_s = 23,04 MS/s`, 2,5 µs se convierten en 58
muestras y 5 µs en 115. El retardo de ida y vuelta es el doble del valor aplicado
por sentido. La campaña se ejecuta desde la raíz del repositorio:

```bash
sudo scenario_1ue/scripts/run_grc_ta_campaign.sh
```

Antes de ejecutarla, inicie el núcleo y el RIC, y asegúrese de que no haya CU, DU,
UE ni broker activos. Los archivos de salida se crean en `results/grc_smoke/`,
que se excluye de Git.
