# Escenario con USRP B210 y terminal comercial

Este escenario sustituye la radio virtual por una USRP B210. Utiliza la
configuración de CU y DU situada en `config/`, Open5GS, el Near-RT RIC y la xApp
de telemetría. El terminal es un equipo comercial provisionado en el núcleo.

## Arranque

Desde la raíz del repositorio, use una terminal para cada proceso:

```bash
shared/scripts/01_start_core.sh scenario_usrp/config/subscribers.csv usrp
shared/scripts/02_start_ric.sh
scenario_usrp/scripts/03_start_cu.sh
scenario_usrp/scripts/05_start_du.sh
scenario_usrp/scripts/08_start_xapp.sh
```

Después del registro del terminal se puede generar tráfico con los scripts de
`scenario_usrp/scripts/traffic/` o ejecutar una captura completa con
`scenario_usrp/scripts/run_experiment.sh`.

Los parámetros locales de los binarios y de la USRP se leen desde `.env`; las
credenciales de abonado se guardan en `config/subscribers.csv`. Ambos archivos
están excluidos de Git y disponen de plantillas públicas.

## Evidencia incluida

`results/` conserva las salidas utilizadas para comparar cuatro posiciones:

- un CSV de telemetría de la xApp por posición;
- una salida `iperf3` de bajada;
- una salida `iperf3` de subida.

En los CSV históricos, la columna `rsrp_dbm` contiene la estimación de potencia
PUSCH recibida por la DU. No es el RSRP descendente medido por el terminal y se
usa únicamente de forma relativa. La columna `timing_advance_us` de esos CSV
procede del estimador residual anterior a la extensión final del TA; se conserva
como parte del registro original, pero no se usa para comparar distancias.

Los valores derivados y el criterio de selección se resumen en
`experiment_results_b210.md`.
