# Guía del Escenario 2: Broker RF de GNU Radio para Simulación Multi-UE

Esta guía detalla la fundamentación física, la configuración detallada en la interfaz gráfica (**GNU Radio Companion - GRC**) y los archivos de configuración requeridos para interconectar **3 UEs concurrentes** con el gNodeB utilizando GNU Radio como broker de canal RF virtual.

---

## 1. Fundamento Teórico: ¿Por qué es necesario un Broker?

En el **Enlace Descendente (Downlink - DL)**, la Unidad Distribuida (DU) actúa como transmisor y los UEs como receptores. Dado que la DU transmite por ZeroMQ en un puerto PUB (Publisher), múltiples UEs (SUB - Subscribers) pueden suscribirse a ese mismo puerto. Todos los UEs reciben la misma señal y la decodifican de forma independiente.

En el **Enlace Ascendente (Uplink - UL)**, la situación es diferente. Múltiples UEs transmiten simultáneamente en la misma frecuencia física de subida. En el mundo real (el aire), las ondas electromagnéticas se propagan e interfieren constructiva o destructivamente en la antena receptora. Matemáticamente, esto equivale a **sumar las muestras complejas de I/Q en el dominio del tiempo** muestra a muestra.

Si intentamos conectar directamente los sockets ZeroMQ de los 3 UEs a la entrada RX de la DU:
* ZeroMQ no realiza operaciones matemáticas sobre las tramas.
* En su lugar, ZeroMQ intercalará los paquetes de muestras (p. ej., paquete de UE 1, luego paquete de UE 2, luego paquete de UE 3).
* Esto destruye por completo la estructura temporal de las tramas de radiofrecuencia, causando que el estimador físico de la DU falle y pierda la sincronización, imposibilitando la conexión.

**La solución:** El broker de GNU Radio actúa como el "aire virtual". Recibe los flujos de muestras I/Q individuales de cada UE, aplica los efectos del canal (atenuación y retardo), suma matemáticamente los flujos muestra a muestra y envía un único flujo combinado a la entrada RX de la DU.

---

## 2. Construcción del Flujograma en GNU Radio Companion (GUI)

Abre **GNU Radio Companion** (`gnuradio-companion`) y crea un nuevo flujograma configurando las siguientes propiedades del bloque **Options**:
* **Id:** `rf_broker_multiue`
* **Title:** `Multi-UE RF Broker`
* **Generate Options:** `No GUI` (o `QT GUI` si quieres monitorizar con gráficas de espectro).

### 2.1. Bloques Globales (Variables)
Crea o edita los siguientes bloques de variables:
* **samp_rate (Variable):** `23.04e6` (23.04 Msps, correspondiente a 20 MHz de ancho de banda).

---

### 2.2. Camino de Enlace Descendente (Downlink: DU TX -> UEs RX)

Este bloque divide la señal de transmisión de la DU en tres caminos independientes para cada UE.

1. **Bloque Source (DU TX):**
   * **Bloque:** `ZMQ SUB Source`
   * **Type:** `Complex`
   * **Address:** `tcp://127.0.0.2:2000` (Conecta al puerto TX de la DU)
   * **Connection:** `Connect` (o `bind=False` en Python)

2. **Camino UE 1 (Cercano - 750m):**
   * Conecta la salida de `ZMQ SUB Source` a un bloque `Delay`.
     * **Delay (Samples):** `58` (Equivale a $2.5\ \mu\text{s}$ de retardo de propagación de ida).
   * Conecta el `Delay` a un bloque `Multiply Const`.
     * **Constant:** `1.0` (Sin atenuación adicional).
   * Conecta la salida a un bloque `ZMQ PUB Sink`.
     * **Type:** `Complex`
     * **Address:** `tcp://127.0.0.3:2000` (Punto de entrada para UE 1 RX)
     * **Connection:** `Bind` (el broker crea el socket, `bind=True`)

3. **Camino UE 2 (Medio - 1500m):**
   * Conecta la salida de `ZMQ SUB Source` a un bloque `Delay`.
     * **Delay (Samples):** `115` (Equivale a $5.0\ \mu\text{s}$ de retardo de propagación).
   * Conecta el `Delay` a un bloque `Multiply Const`.
     * **Constant:** `0.5` (Atenuación de amplitud, simula pérdidas de propagación en espacio libre).
   * Conecta la salida a un bloque `ZMQ PUB Sink`.
     * **Type:** `Complex`
     * **Address:** `tcp://127.0.0.4:2000` (Punto de entrada para UE 2 RX)
     * **Connection:** `Bind`

4. **Camino UE 3 (Lejano - 2250m):**
   * Conecta la salida de `ZMQ SUB Source` a un bloque `Delay`.
     * **Delay (Samples):** `173` (Equivale a $7.5\ \mu\text{s}$ de retardo de propagación).
   * Conecta el `Delay` a un bloque `Multiply Const`.
     * **Constant:** `0.2` (Alta atenuación).
   * Conecta la salida a un bloque `ZMQ PUB Sink`.
     * **Type:** `Complex`
     * **Address:** `tcp://127.0.0.5:2000` (Punto de entrada para UE 3 RX)
     * **Connection:** `Bind`

---

## 2.3. Camino de Enlace Ascendente (Uplink: UEs TX -> DU RX)

Este bloque recibe las transmisiones individuales de los 3 UEs, simula sus canales y los suma.

1. **Bloques Source de los UEs:**
   * **ZMQ SUB Source (UE 1 UL):** Address `tcp://127.0.0.3:2001`, Type Complex, Connection `Bind`.
   * **ZMQ SUB Source (UE 2 UL):** Address `tcp://127.0.0.4:2001`, Type Complex, Connection `Bind`.
   * **ZMQ SUB Source (UE 3 UL):** Address `tcp://127.0.0.5:2001`, Type Complex, Connection `Bind`.

2. **Caminos de Canal de Subida (Uplink Channel):**
   * Cada una de las 3 salidas se conecta a su propia pareja de `Delay` y `Multiply Const` para reflejar simétricamente el canal de subida:
     * **UE 1:** `Delay` = 58 samples | `Multiply Const` = 1.0
     * **UE 2:** `Delay` = 115 samples | `Multiply Const` = 0.5
     * **UE 3:** `Delay` = 173 samples | `Multiply Const` = 0.2

3. **Suma de Señales:**
   * Crea un bloque **Add** (Type: Complex, Num Inputs: 3).
   * Conecta la salida de los 3 bloques `Multiply Const` de subida a las 3 entradas del bloque **Add**.

4. **Bloque Sink (DU RX):**
   * Conecta la salida de **Add** a un bloque `ZMQ PUB Sink`.
     * **Type:** `Complex`
     * **Address:** `tcp://127.0.0.2:2001` (Conecta al puerto RX de la DU)
     * **Connection:** `Connect` (dado que la DU ya abre el puerto en modo Bind)

---

## 3. Justificación Fisiológica de los Parámetros de Canal

### 3.1. Cálculo del Retardo de Propagación en Muestras

La velocidad de la luz en el aire es de aproximadamente $c = 3 \times 10^8\ \text{m/s}$.
Para un terminal a una distancia $d$, el retardo electromagnético (ida) es $\tau = \frac{d}{c}$.

A una tasa de muestreo de $f_s = 23.04\ \text{Msps}$, el tiempo que transcurre entre muestra y muestra es de:
$$T_s = \frac{1}{23.04 \times 10^6} \approx 43.4\ \text{ns}$$

Por lo tanto, el número de muestras de retardo ($N_{\text{samples}}$) es:
$$N_{\text{samples}} = \tau \times f_s = \frac{d}{c} \times f_s$$

* **UE 1 (Cercano - 750 m):**
  $$\tau_1 = \frac{750}{3 \times 10^8} = 2.5\ \mu\text{s} \implies N_1 = 2.5\ \mu\text{s} \times 23.04\ \text{MHz} = 57.6 \approx 58\ \text{muestras}$$
  *El gNodeB medirá un avance temporal total (ida y vuelta) de $2 \times 2.5\ \mu\text{s} = 5.0\ \mu\text{s}$.*

* **UE 2 (Medio - 1500 m):**
  $$\tau_2 = \frac{1500}{3 \times 10^8} = 5.0\ \mu\text{s} \implies N_2 = 5.0\ \mu\text{s} \times 23.04\ \text{MHz} = 115.2 \approx 115\ \text{muestras}$$
  *El gNodeB medirá un avance temporal total de $10.0\ \mu\text{s}$.*

* **UE 3 (Lejano - 2250 m):**
  $$\tau_3 = \frac{2250}{3 \times 10^8} = 7.5\ \mu\text{s} \implies N_3 = 7.5\ \mu\text{s} \times 23.04\ \text{MHz} = 172.8 \approx 173\ \text{muestras}$$
  *El gNodeB medirá un avance temporal total de $15.0\ \mu\text{s}$.*

### 3.2. Parámetro de Atenuación (Multiply Const)
Para simular el debilitamiento de la señal debido a la distancia de forma lineal (sin recurrir a modelos complejos logarítmicos como COST-231):
* **UE 1 (Cercano):** Factor 1.0 (Sin atenuación). Simula un nivel óptimo de cobertura (RSRP máximo).
* **UE 2 (Medio):** Factor 0.5 (Atenuación del 50% en voltaje de la señal). Simula atenuación intermedia.
* **UE 3 (Lejano):** Factor 0.2 (Atenuación del 80%). Simula una posición en el límite de la celda.

---

## 4. Configuración del Entorno de Red y Archivos srsRAN

Para habilitar este despliegue con 3 UEs, los archivos de srsRAN deben ser configurados para apuntar a los sockets del broker de GNU Radio en lugar de direccionamientos directos.

### 4.1. Unidad Distribuida (`srsdu.yaml`)
Sección de radio modificada:
```yaml
ru_sdr:
  device_driver: zmq
  device_args: tx_port=tcp://127.0.0.2:2000,rx_port=tcp://127.0.0.2:2001,base_srate=23.04e6
```

### 4.2. Terminales (`ue1.conf`, `ue2.conf`, `ue3.conf`)
Cada UE se enlazará a un socket exclusivo provisto por el broker y a su propio namespace de red:

* **UE 1:**
  * Sockets: `tx_port=tcp://127.0.0.3:2001,rx_port=tcp://127.0.0.3:2000`
  * USIM: IMSI `001010123456780`
  * Red: Namespace `ue1`, dispositivo `tun_srsue`

* **UE 2:**
  * Sockets: `tx_port=tcp://127.0.0.4:2001,rx_port=tcp://127.0.0.4:2000`
  * USIM: IMSI `001010123456781`
  * Red: Namespace `ue2`, dispositivo `tun_srsue`

* **UE 3:**
  * Sockets: `tx_port=tcp://127.0.0.5:2001,rx_port=tcp://127.0.0.5:2000`
  * USIM: IMSI `001010123456782`
  * Red: Namespace `ue3`, dispositivo `tun_srsue`
