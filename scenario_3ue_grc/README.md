# Escenario 3: Simulación Multiusuario Concurrente con GNU Radio RF Broker

Este escenario valida la capacidad del gNodeB desagregado (srsDU y srsCU) para dar soporte a múltiples terminales móviles (3 UEs) de forma concurrente, utilizando un canal de radiofrecuencia virtual emulado a través de **GNU Radio** como sumador y canalizador de muestras I/Q en el enlace ascendente (Uplink).

---

## 1. Estructura de la Topología y Direccionamiento

Múltiples terminales se ejecutan simultáneamente, cada uno aislado en su propio espacio de nombres de red (*network namespace*) para evitar colisiones de enrutamiento y adquirir direccionamiento dinámico del Core 5G (Open5GS):

* **gNodeB DU (srsdu)**: Conectado al broker de GNU Radio (DU TX `tcp://127.0.0.2:2000` \| DU RX `tcp://127.0.0.2:2001`).
* **UE 1**: Namespace `ue1` \| IP `10.45.1.2` \| Sockets `127.0.0.3:2000` (RX), `127.0.0.3:2001` (TX).
* **UE 2**: Namespace `ue2` \| IP `10.45.1.3` \| Sockets `127.0.0.4:2000` (RX), `127.0.0.4:2001` (TX).
* **UE 3**: Namespace `ue3` \| IP `10.45.1.4` \| Sockets `127.0.0.5:2000` (RX), `127.0.0.5:2001` (TX).

Cada camino de canal en el Broker de GNU Radio tiene configurados retardos y atenuaciones diferenciados simétricos para representar distintas distancias físicas respecto a la antena receptora de la DU (cercano, medio y lejano).

---

## 2. Guía de Ejecución Paso a Paso

Para evitar problemas de sincronización física de las muestras y bloqueos en los sockets de ZeroMQ, los componentes deben iniciarse estrictamente en el siguiente orden, utilizando una terminal o pestaña independiente por componente:

| Paso | Componente | Comando a Ejecutar | Verificación / Esperar a |
| :--- | :--- | :--- | :--- |
| **1** | **Core Open5GS** | `bash shared/scripts/01_start_core.sh scenario_3ue_grc/config/subscribers_grc.csv` | Comprobar que los contenedores estén levantados y saludables. |
| **2** | **Near-RT RIC** | `bash shared/scripts/02_start_ric.sh` | Esperar a que todos los contenedores (incluyendo `ric_e2mgr`) reporten estado `Healthy`. |
| **3** | **Unidad Central (srsCU)** | `bash shared/scripts/03_start_cu.sh` | Comprobar que aparezca `N2 setup successful` y `AMF connected`. |
| **4** | **RF Broker (GNU Radio)** | `python3 scenario_3ue_grc/scripts/rf_broker.py` | Esperar traza `[Broker] GNU Radio flowgraph initialized successfully.` |
| **5** | **Unidad Distribuida (srsDU)** | `bash scenario_3ue_grc/scripts/05_start_du_grc.sh` | Confirmar las trazas `F1 Setup Response` y `E2 Setup Response`. |
| **6** | **Namespaces de Red** | `bash scenario_3ue_grc/scripts/06_setup_netns_multi.sh` | Ejecución única e instantánea para habilitar los namespaces locales. |
| **7.1** | **UE 1** (Terminal 1) | `bash scenario_3ue_grc/scripts/07_start_ue.sh 1` | `RRC Connected` $\rightarrow$ **Mantener esta terminal abierta.** |
| **7.2** | **UE 2** (Terminal 2) | `bash scenario_3ue_grc/scripts/07_start_ue.sh 2` | `RRC Connected` $\rightarrow$ **Mantener esta terminal abierta.** |
| **7.3** | **UE 3** (Terminal 3) | `bash scenario_3ue_grc/scripts/07_start_ue.sh 3` | `RRC Connected` $\rightarrow$ **Mantener esta terminal abierta.** |
| **8** | **xApp de Telemetría** | `bash scenario_1ue/scripts/08_start_xapp.sh` | Visualización en tiempo real del reporte de 3 UEs con RSRP, volumen DL y Timing Advance. |

---

## 3. Notas Técnicas y Resolución de Problemas

### Concurrencia Obligatoria
Los UEs deben iniciarse y **mantenerse en ejecución al mismo tiempo**. Si se detiene una instancia de un UE antes de ejecutar la otra, la emulación del broker no podrá consolidar los reportes agregados ni se podrá verificar la planificación MAC concurrente.

### Bloqueo de Sockets de ZeroMQ
Si los terminales fallan en conectar tras un reinicio rápido, es probable que existan sockets huérfanos o buffers de ZeroMQ con datos acumulados. Ejecute `shared/scripts/stop_all.sh` para matar todos los procesos en segundo plano de srsRAN y contenedores Docker, espere unos segundos, y reinicie en el orden especificado.

### Tráfico de Datos
Para generar tráfico de bajada hacia los UEs y forzar al planificador de la DU a repartir PRBs, puede emplear el script de tráfico provisto:
```bash
# Iniciar iPerf3 en enlace descendente hacia UE 1 por 60 segundos a 10 Mbps
shared/scripts/traffic/iperf_dl.sh ue1 60 10M
```
