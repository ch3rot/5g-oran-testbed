# Evidencia de la campaña con USRP B210

Este archivo documenta únicamente los datos conservados en `results/`. La
campaña utilizó una celda FDD en banda 5, un ancho de banda de 10 MHz, una USRP
B210 y un terminal comercial.

## Archivos

Cada posición contiene:

- `xapp_telemetry.csv`: indicaciones recibidas por la xApp;
- `iperf_dl.log`: tráfico UDP descendente con una consigna de 10 Mbit/s;
- `iperf_ul.log`: tráfico ascendente generado desde el terminal.

Las carpetas históricas se corresponden con estas posiciones:

| Carpeta | Posición utilizada en el trabajo |
|---|---|
| `menos_de_1m` | aproximadamente 0,8 m |
| `de_1_a_10m` | aproximadamente 5 m, interior |
| `mas_de_10m` | aproximadamente 12 m, interior |
| `fuera_lab` | aproximadamente 18 m, con cerramientos |

## Resultados derivados

La potencia media se calcula con las observaciones no vacías de la columna
histórica `rsrp_dbm`, mediante promedio en potencia lineal y conversión posterior
a dBm. Esa columna representa potencia PUSCH estimada por la DU, no RSRP
descendente del terminal.

| Posición | Observaciones PUSCH | Potencia media PUSCH (dBm) | DL (Mbit/s) | UL (Mbit/s) |
|---|---:|---:|---:|---:|
| 0,8 m | 27 | -89,26 | 10,0 | 33,3 |
| 5 m | 18 | -94,31 | 10,0 | 20,5 |
| 12 m | 17 | -95,98 | 10,0 | 18,7 |
| 18 m, exterior | 22 | -109,25 | 10,0 | 2,88 |

No se realizó una calibración instrumental de potencia. Por ello, los valores
PUSCH solo permiten una comparación relativa entre posiciones. Las muestras de
`timing_advance_us` son del estimador residual empleado en la captura original y
no se utilizan como medida del TA ordenado ni como estimación de distancia.
