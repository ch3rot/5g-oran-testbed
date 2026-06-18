# Registro de Pruebas y Resultados de Rendimiento (MIMO 2x2 - USRP B210)

Este documento registra las pruebas y mediciones de rendimiento de la red 5G en el escenario real del USRP con la configuración de alta capacidad para la placa **USRP B210**.

---

## 1. Configuración de Hardware y Red Activa

* **Dispositivo de Radio SDR:** USRP B210 (operando en USB 3 con reloj interno GPSDO).
* **Configuración de Antenas:** **MIMO 2x2 (2T2R)** (2 antenas activas en puertos TX/RX A y B).
* **Banda de Frecuencia:** **Banda 3 (1800 MHz FDD)**.
  * *Frecuencia Central DL:* $1842.5\text{ MHz}$ (`dl_arfcn: 368500`).
  * *Frecuencia Central UL:* $1747.5\text{ MHz}$.
  * *Rejilla SSB (Sincronización):* `dl_ssb_arfcn: 366970`.
* **Ancho de Banda del Canal (BW):** **$20\text{ MHz}$** (`USRP_BW_MHZ=20`).
* **Tasa de Muestreo (SDR Sample Rate):** **$30.72\text{ MS/s}$** (`USRP_SRATE=30.72`).
* **Identificadores de Red (PLMN/TAC):** PLMN `21405` (SIMs reales de laboratorio), TAC `7`, PCI `1`.
* **Configuración de Ganancia y Potencia (USRP):**
  * *Ganancia de Recepción (Rx Gain):* `45 dB` (`USRP_RX_GAIN=45`)
  * *Ganancia de Transmisión (Tx Gain):* `75 dB` (`USRP_TX_GAIN=75`)
  * *Offset de Calibración:* `35 dB` (`USRP_CAL_OFFSET=35`)
* **Identificador E2 Node (DU):** `gnbd_214_005_0000019b_5` (MCC=214, MNC=05, gNB=411, DU=5).


---

## 2. Parámetros Críticos de Software (srsdu.yaml)

Para hacer viable la transmisión en MIMO 2x2 con la USRP B210, se configuraron y validaron los siguientes parámetros:

* **MIMO 2T2R:** `nof_antennas_dl: 2` y `nof_antennas_ul: 2` en la celda.
* **Control Físico Multipuerto:** Activación de formatos DCI no-fallback (`dci_format_0_1_and_1_1: true`).
* **Espacio de Búsqueda Dedicado:** Tipo de espacio de búsqueda de PDCCH para el UE configurado como `ue_dedicated` en lugar de `common` para soportar la señalización multipuerto:
  ```yaml
  pdcch:
    dedicated:
      ss2_type: ue_dedicated
      dci_format_0_1_and_1_1: true
  ```

---

## 3. Pruebas de Tránsito de Datos (iperf3)

Se ejecutaron ráfagas de tráfico UDP de 60 segundos con ancho de banda objetivo de $10\text{ Mbps}$ para verificar el rendimiento en ambos enlaces:

### A. Enlace de Subida (Uplink - UE Físico -> Host)
* **Comando del Servidor (Host):** `timeout 65 iperf3 -s -p 5201 --one-off`
* **Resultado del Test:**
  * **Conexión aceptada** desde la IP del móvil `10.45.1.2`.
  * **Datos transferidos:** $33.9\text{ MBytes}$.
  * **Tasa de bits media (Bitrate):** **$25.0\text{ Mbps}$** de subida sostenido.
  * **Pérdida de paquetes:** $0\%$.

### B. Enlace de Bajada (Downlink - Host -> UE Físico)
* **Comando del Cliente (Host):** `iperf3 -c 10.45.1.2 -p 5201 -t 60 -u -b 10M -i 1`
* **Resultado del Test:**
  * **Conexión exitosa** al servidor iperf3 corriendo en el móvil (`10.45.1.2`).
  * **Datos transferidos:** $71.5\text{ MBytes}$.
  * **Tasa de bits media (Bitrate):** **$10.0\text{ Mbps}$** (clamped al límite UDP configurado).
  * **Pérdida de paquetes:** $0\%$ ($0 / 55638$ datagramas perdidos).

---

## 4. Métricas Capturadas en la xApp (Vía E2SM-KPM)

Durante la generación de tráfico, la xApp recibió indicaciones telemétricas estables a intervalos de 5 segundos. Las lecturas de los UEs activos arrojaron los siguientes datos:

### A. UE ID: 120 (Móvil Físico Activo en Tráfico)
* **Downlink RSRP (Reportado por el móvil al panel):** Entre $-95\text{ dBm}$ y $-105\text{ dBm}$.
* **Uplink RSRP (Medido por el USRP B210 y decodificado en xApp):**
  * Rango de variación dinámico: **$-88\text{ dBm}$** (`raw: -8 dBFS`, `Index: 132`) hasta **$-80\text{ dBm}$** (`raw: 0 dBFS`, `Index: 140`) dependiendo de las ráfagas de subida.
* **Timing Advance (TA):**
  * Variación dinámica registrada: **`0.261 us` (261 ns)**.
  * Compensación de retardo físico estable a corta distancia (30 cm).
* **DL Throughput & Volume:** Registró tasas dinámicas de hasta $146.0\text{ kbps}$ de señalización y ráfagas de volumen acumuladas.

### B. UE ID: 0 y UE ID: 52 (Sesiones en Reposo / Control)
* **RSRP:** En reposo marcan `(no measurement)` o el valor clamped base de `-80 dBm` (debido al cese de PUSCH).
* **Timing Advance (TA):** Reportó fluctuaciones de retardo de canal de control entre **`0.477 us` (477 ns)** y **`0.697 us` (697 ns)**.

---

## 5. Análisis Técnico de la Captura (DU y CU)

1. **Estabilidad MIMO:** La activación de DCI no-fallback y SearchSpace dedicado eliminó los crashes de asignación física de la B210, logrando un registro limpio de la sesión PDU por el AMF/SMF (`IPv4: 10.45.1.2`).
2. **RSRP Dinámico:** La xApp logró romper el valor estático de $-80\text{ dBm}$ y capturó variaciones de potencia de subida reales de hasta $-88\text{ dBm}$ en el receptor físico de la DU.
3. **Retardo Físico de Canal:** El Timing Advance se mantuvo estable por debajo de $1\text{ }\mu\text{s}$, reflejando fielmente el retardo analógico y del bus USB del USRP B210 del laboratorio.

---

## 6. Pruebas de Movilidad y Límite de Cobertura (Prueba de Distancia)

Se realizó una prueba física de desplazamiento alejando el terminal móvil del USRP B210 para validar la respuesta dinámica de la red y el comportamiento telemétrico en la xApp:

* **Incremento del Timing Advance (TA):** A medida que el terminal móvil se alejaba del USRP B210 en el laboratorio, se registró en la xApp un incremento directo en el tiempo de desfase para compensar la distancia física. El TA del UE reportado saltó de valores promedio de **`394 ns`** hasta picos sostenidos de **`715 ns`** y **`734 ns`** (`0.734 us` en la xApp).
* **Degradación del RSRP:** En paralelo con el aumento de la distancia, la potencia de señal recibida en el USRP disminuyó de forma continua. La xApp registró esta caída mediante valores de RSRP de subida progresivamente menores (más negativos), bajando de los $-80\text{ dBm}$ iniciales (corta distancia) hasta registrar un mínimo crítico de **$-111\text{ dBm}$** justo en el límite de la cobertura.

* **Límite de Cobertura y Caída del Enlace:** Al superar una distancia de aproximadamente **5 metros** respecto a las antenas del USRP B210, el RSRP degradado cayó por debajo de la sensibilidad mínima del receptor y la atenuación del canal superó el presupuesto del enlace (configurado con una ganancia de transmisión controlada de $75\text{ dB}$). Al no poder decodificarse el canal de control físico, el móvil perdió el servicio y se desconectó de la celda.

---

## 7. Resultados de Pruebas Comparativas en Banda 5 (n5 - 850 MHz)

Para solventar los problemas de cobertura de la Banda 3 (1800 MHz), se reconfiguró el DU para operar en **Banda 5 (n5)** con un ancho de banda de **10 MHz** (tasa de muestreo de 15.36 MS/s). Con esta configuración, se ejecutaron cuatro escenarios experimentales de posicionamiento y distancia con un terminal móvil comercial.

### Tabla Comparativa de Métricas Experimentales

### Tabla Comparativa de Métricas Experimentales (Promedio de Potencia Lineal)

Para garantizar el rigor matemático y físico en la memoria del TFM, los promedios de **RSRP** se calculan realizando la media en el **dominio lineal de potencia (mW)** y convirtiendo el resultado final de vuelta a escala logarítmica (dBm):
$$P_{\text{avg (dBm)}} = 10 \log_{10} \left( \frac{1}{N} \sum_{i=1}^N 10^{P_i\text{ (dBm)} / 10} \right)$$

| Escenario / Distancia | RSRP Promedio Lineal (dBm) | TA Promedio ($\mu$s) | TA Promedio (ns) | DL Throughput (Mbps) | UL Throughput (Mbps) | DL Jitter (ms) | Pérdida de Paquetes DL |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Menos de 1 metro** | $-89.2$ | $0.503$ | $503$ | $10.0$ | $33.3$ | $0.107$ | $0\%$ ($0/55638$) |
| **De 1 a 10 metros** | $-94.3$ | $0.529$ | $529$ | $10.0$ | $20.5$ | $0.146$ | $0\%$ ($0/55638$) |
| **Más de 10 metros** | $-96.0$ | $0.554$ | $554$ | $10.0$ | $18.7$ | $0.260$ | $0\%$ ($0/55638$) |
| **Fuera de Lab (Paredes)** | $-108.6$ | $0.599$ | $599$ | $10.0$ | $2.88$ | $0.223$ | $0\%$ ($0/55638$) |

---

### Análisis Técnico y Científico de los Resultados (TFM)

#### 1. Rigor Metodológico: Promedio Lineal vs. Promedio Logarítmico de RSRP
Es un error común en la literatura realizar la media aritmética directa de valores en decibelios (dBm), ya que el decibelio es una unidad logarítmica no lineal. 
- **Promedio Logarítmico (Aritmético en dBm):** Representa la media geométrica en el dominio lineal. Es útil para analizar el comportamiento del *shadowing* (desvanecimiento lento), que sigue una distribución log-normal.
- **Promedio Lineal (Promedio de Potencia en mW):** Refleja la verdadera potencia física promedio recibida por el receptor. En escenarios con alta variación (como `fuera_lab`), los valores con mayor señal dominan la potencia total. Por ejemplo, en `fuera_lab`, incluir valores de reposo sin transmisión (ruido base de $-117\text{ dBm}$) sesga el promedio aritmético a $-110.1\text{ dBm}$, mientras que la media de potencia lineal real durante la transmisión activa es de **$-108.6\text{ dBm}$**.

#### 2. Incremento de Cobertura de la Banda 5 (n5) vs Banda 3 (n3)
La diferencia en el desempeño de cobertura es sobresaliente. Mientras que en la **Banda 3 (1800 MHz)** el enlace se caía de manera fulminante al superar los **5 metros** (debido a la atenuación del espacio libre y obstáculos), la **Banda 5 (850 MHz)** logró sostener la conexión de datos activa incluso en la posición **Fuera de Lab (atrás de paredes)** con una atenuación severa, registrando niveles de potencia estables durante la transmisión. Esto demuestra empíricamente el beneficio de la propagación en sub-GHz para cobertura indoor en celdas privadas.

#### 3. Comportamiento del RSRP Activo vs Reposo (Fallbacks)
En la telemetría recolectada de la xApp se aprecia una particularidad física de srsRAN: en reposo (cuando el móvil no transmite datos), el DU no tiene asignaciones físicas activas en el canal de subida (PUSCH). Por ello, el RSRP cae a niveles de ruido base de $-117\text{ dBm}$ (o marca celdas vacías). En el momento en que se inicia el tráfico UDP (o incluso la señalización de control TCP), la DU decodifica el canal físico de subida y estima el RSRP de manera precisa (ej. subiendo a valores reales de $-108$ a $-111\text{ dBm}$ en el escenario exterior).

#### 3. Asimetría Extrema en Throughput Downlink/Uplink
Se observa una fuerte asimetría en los límites de capacidad de los dos enlaces a medida que se aumenta la distancia:
- **Downlink (USRP $\rightarrow$ UE):** El rendimiento se mantuvo perfectamente saturado a los **$10.0\text{ Mbps}$** de consigna (UDP) en todos los escenarios, con $0\%$ de pérdidas. La potencia de transmisión de la estación base (USRP B210) es suficiente para vencer las pérdidas de trayecto.
- **Uplink (UE $\rightarrow$ USRP):** El rendimiento disminuyó drásticamente desde los **$33.3\text{ Mbps}$** a menos de 1m, bajando a **$20.5\text{ Mbps}$** en distancias medias, y colapsando a solo **$2.88\text{ Mbps}$** fuera del laboratorio. Esto se debe a la limitación de la potencia de transmisión del amplificador y antena del smartphone comercial (típica limitación de Uplink budget de las redes celulares).

#### 4. Correlación de Timing Advance (TA) con la Distancia
Aunque la resolución temporal del Timing Advance en las redes móviles está discretizada en pasos (normalmente múltiplos de $\sim 39\text{ ns}$ o $\sim 78\text{ ns}$ según el SCS), los promedios calculados por la DU y recolectados por la xApp muestran una correlación lineal ascendente con la distancia:
$$\text{Menos de 1m: } 503\text{ ns} \rightarrow \text{1-10m: } 529\text{ ns} \rightarrow \text{>10m: } 554\text{ ns} \rightarrow \text{Fuera de Lab: } 599\text{ ns}$$
Este aumento progresivo de la latencia de ida y vuelta (RTT) valida la capacidad del bucle de sincronización de la base station y la correcta lectura telemétrica de la xApp en tiempo real.



