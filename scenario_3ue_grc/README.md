# Configuración experimental para tres UE

Este directorio conserva la topología propuesta para conectar tres instancias
de `srsue` a una DU mediante GNU Radio y ZeroMQ. Cada UE dispone de un espacio
de nombres y de un par de extremos ZeroMQ independiente. El diagrama de flujo
`scripts/rf_broker.grc` reparte el enlace descendente, introduce retardos por
rama y combina las señales ascendentes.

## Estado de validación

La asociación concurrente de los tres UE **no quedó validada**. En el último
intento, la DU recibió tramas I/Q incompletas y ningún terminal completó el
registro. Las trazas de ese diagnóstico se eliminaron porque no constituyen
resultados experimentales.

El archivo Python generado durante esos intentos también se retiró: no era una
implementación reproducible del transporte REQ/REP utilizado por srsRAN. El
archivo `.grc` se conserva como fuente editable de la topología, no como prueba
de una campaña completada.

## Configuración conservada

| Terminal | Espacio de nombres | Extremos ZeroMQ | Retardo propuesto por sentido |
|---|---|---|---:|
| UE1 | `ue1` | `127.0.0.3:2000/2001` | 58 muestras |
| UE2 | `ue2` | `127.0.0.4:2000/2001` | 115 muestras |
| UE3 | `ue3` | `127.0.0.5:2000/2001` | 173 muestras |

La DU utiliza `127.0.0.2:2000/2001`. Las ganancias propuestas son unitarias,
por lo que el único estímulo previsto es el retardo digital.

## Trabajo necesario antes de reutilizarla

1. Regenerar el broker a partir de `scripts/rf_broker.grc` con una versión
   compatible de GNU Radio.
2. Comprobar primero una sola rama y verificar que DU y UE intercambian tramas
   completas de 23 040 muestras.
3. Añadir las ramas restantes y confirmar el registro simultáneo de los tres UE.
4. Solo entonces iniciar la xApp y generar tráfico con `iperf3`.

Los CSV de abonados reales y cualquier salida bajo `results/` son locales y no
se versionan.
