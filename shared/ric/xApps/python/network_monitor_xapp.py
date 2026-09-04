#!/usr/bin/env python3
# =============================================================================
# network_monitor_xapp.py — 5G Network Monitor xApp via E2SM-KPM
# =============================================================================
#
# This xApp subscribes to the DU E2 Node (srsdu or monolithic gNB) to
# obtain network metrics through the E2SM-KPM (Key Performance Measurement)
# service.
#
# WHAT IS AN xApp?
# ----------------
# An xApp is an application that runs on top of the Near-RT RIC (RAN Intelligent
# Controller). It communicates with the RAN nodes (gNB, DU, CU) through the
# E2 interface to:
#   - MONITOR: Subscribe to metrics via KPM (this xApp)
#   - CONTROL: Send control commands via RC (e.g., change PRB quota)
#
# COMMUNICATION FLOW:
# -------------------
#   1. The xApp sends a Subscription Request (REST API) to the Subscription
#      Manager (submgr) indicating the metrics it wants and their periodicity.
#   2. The submgr forwards it to e2term, which sends it to the E2 Node (gNB/DU).
#   3. The E2 Node starts sending RIC_INDICATION messages (via RMR) containing
#      the requested metrics at the configured reporting period rate.
#   4. The xApp receives the indications in an RMR loop, decodes the ASN.1
#      and calls the callback registered for each subscription.
#   5. Upon exit (Ctrl+C), the xApp sends Unsubscribe and cleans up resources.
#
# KPM REPORT STYLES:
# ------------------
#   Style 1: CELL-level metrics (no breakdown per UE)
#   Style 2: Metrics of a SINGLE UE (the ID is given in the subscription)
#   Style 3: Metrics of UEs satisfying a condition (1 metric only)
#   Style 4: Metrics of UEs satisfying conditions (multiple metrics)
#   Style 5: Metrics of an explicit list of UE IDs
#
# METRICS REQUESTED BY THIS xApp:
# ------------------------------
#   (1) PUSCH received-power estimate at the DU.
#       This srsRAN provider exposes it under the legacy KPM name "RSRP", but
#       the source is pusch_rsrp_db. It is not downlink RSRP reported by the UE.
#
#   (2) DRB.RlcSduTransmittedVolumeDL — Transmitted downlink data volume
#       at the RLC level (in kbits). The user requested SDAP, but SDAP
#       sits above PDCP in the protocol stack:
#           SDAP → PDCP → RLC → MAC → PHY
#       srsRAN does not implement metrics at the SDAP or PDCP level for the DU.
#       The RLC metric is the closest available alternative. PDCP metrics
#       (DRB.PdcpSduVolumeDL) exist in the spec but are reported by the CU-UP,
#       not the DU.
#
#   (3) DRB.UEThpDl — Downlink throughput per UE (in kbps). Included as
#       a useful complementary metric.
#
#   (4) Number of connected UEs — No KPM metric is implemented for this in
#       srsRAN (RRC.ConnMean is defined for the CU, not the DU).
#       SOLUTION: We use KPM Report Style 4 which reports metrics PER UE.
#       We count the number of UE IDs in each indication to derive the number
#       of active UEs.
#
#   (5) Timing Advance (TA) — Implemented via srsRAN source patch.
#       Exposed as "MNC.UE-TimingAdvance" in nanoseconds. It represents
#       the absolute accumulated Timing Advance (RAR initial timing +
#       closed-loop MAC CE delta corrections) tracking the timing of each UE.
#
# RUNNING:
# --------
#   From inside the python_xapp_runner container (where lib/ is available):
#     docker compose exec python_xapp_runner ./network_monitor_xapp.py
#     docker compose exec python_xapp_runner ./network_monitor_xapp.py \
#       --e2_node_id gnbd_001_001_00019b_0 --report_period 1000
#
# =============================================================================

import os
import json
import time
import datetime
import argparse
import signal
from lib.xAppBase import xAppBase

# ---- Shared Data Layer (SDL) ----
# El estado consolidado se publica en el SDL del Near-RT RIC (Redis del dbaas),
# desde donde lo lee el servidor MCP (mcp_server.py) de forma desacoplada.
# Se asegura el direccionamiento del dbaas aunque el .env no exporte el puerto.
os.environ.setdefault("DBAAS_SERVICE_HOST", os.environ.get("DBAAS_SERVICE_HOST", "10.0.2.12"))
os.environ.setdefault("DBAAS_SERVICE_PORT", os.environ.get("DBAAS_PORT", "6379"))
try:
    from ricsdl.syncstorage import SyncStorage
except Exception:  # pragma: no cover - SDL opcional si la librería no está
    SyncStorage = None

# Espacio de nombres reservado en el SDL para esta xApp.
SDL_NAMESPACE = "network_monitor"


class NetworkMonitorXapp(xAppBase):
    """
    Network monitoring xApp.

    Inherits from xAppBase, which provides:
      - self.e2sm_kpm: E2SM-KPM module for subscriptions and decoding
      - self.e2sm_rc:  E2SM-RC module for control (not used here)
      - self.subscribe() / self.unsubscribe(): subscription management
      - self._run(): internal loop receiving RMR messages
    """

    def __init__(self, config, http_server_port, rmr_port, rx_gain=45, cal_offset=35, csv_output=''):
        # Base class initialization.
        # This starts the HTTP server (to receive submgr REST responses)
        # and opens the RMR socket (to receive RIC_INDICATION from e2term).
        super().__init__(config, http_server_port, rmr_port)

        # USRP receiver gain and calibration offset for RSRP dBm calculations
        self.rx_gain = rx_gain
        self.cal_offset = cal_offset
        self.csv_output = csv_output

        # Initialize CSV file with headers if it doesn't exist or is empty
        if self.csv_output:
            import os
            import csv
            file_exists = os.path.isfile(self.csv_output)
            # Ensure parent directory exists
            csv_dir = os.path.dirname(os.path.abspath(self.csv_output))
            if csv_dir and not os.path.exists(csv_dir):
                os.makedirs(csv_dir, exist_ok=True)
            try:
                with open(self.csv_output, mode='a', newline='') as f:
                    writer = csv.writer(f)
                    if not file_exists or os.path.getsize(self.csv_output) == 0:
                        writer.writerow(['timestamp', 'indication_num', 'ue_id', 'pusch_power_dbm', 'dl_volume_mb', 'dl_throughput_kbps', 'timing_advance_us'])
            except Exception as csv_err:
                print("Failed to initialize CSV output file: {}".format(csv_err))

        # ---- Internal state to aggregate data between indications ----

        # Cumulative DL volume transmitted per UE (in MB).
        # Key: ue_id (int), Value: accumulated MB.
        self.ue_cumulative_dl_volume_mb = {}

        # Last PUSCH received-power estimate per UE, calculated by the DU.
        self.ue_last_pusch_power = {}

        # Last DL throughput per UE (kbps).
        self.ue_last_thp_dl = {}

        # Count of received indications (for stats).
        self.indication_count = 0

        # ---- Conexión al Shared Data Layer (SDL / Redis del dbaas) ----
        # La xApp solo recolecta y PUBLICA el estado; la atención a clientes
        # externos recae en el servidor MCP, que LEE de este mismo SDL.
        self.sdl = None
        if SyncStorage is not None:
            try:
                self.sdl = SyncStorage()
                print("[SDL] Conectado al Shared Data Layer (namespace '{}').".format(SDL_NAMESPACE))
            except Exception as sdl_err:
                print("[SDL] No se pudo conectar al SDL: {}. La xApp seguirá sin publicar estado.".format(sdl_err))

    # =====================================================================
    # CALLBACK: Invoked whenever a RIC_INDICATION is received from the DU
    # =====================================================================
    def on_kpm_indication(self, e2_agent_id, subscription_id,
                          indication_hdr, indication_msg):
        """
        Callback executed by xAppBase RMR loop when a RIC_INDICATION
        message (type 12050) matches our subscription.

        Parameters:
          e2_agent_id:     ID of the E2 node sending the indication (str)
          subscription_id: E2 Subscription ID (int)
          indication_hdr:  Decoded ASN.1 Header (bytes)
          indication_msg:  Decoded ASN.1 Message (bytes)

        The header contains the collection start timestamp.
        The message contains the measurement data according to the Report Style.
        """
        self.indication_count += 1

        # --- Decode KPM header ---
        # Contains colletStartTime: NTP timestamp of the start of the measurement.
        hdr_info = self.e2sm_kpm.extract_hdr_info(indication_hdr)
        timestamp = hdr_info['colletStartTime']

        # --- Decode measurement message ---
        # extract_meas_data() automatically detects the format (F1/F2/F3)
        # based on the Report Style and returns a dict:
        #   Style 1,2 → {"measData": {metric: [values]}, "granulPeriod": ms}
        #   Style 3,4,5 → {"ueMeasData": {ue_id: {"measData": {metric: [values]}}}}
        meas_data = self.e2sm_kpm.extract_meas_data(indication_msg)

        # --- Process metrics per UE (Style 4 → F3 format) ---
        ue_meas = meas_data.get("ueMeasData", {})
        num_connected_ues = len(ue_meas)

        # Print report header
        print("\n" + "=" * 70)
        print("  NETWORK REPORT #{} — {}".format(
            self.indication_count, timestamp))
        print("  E2 Node: {} | Subscription ID: {}".format(
            e2_agent_id, subscription_id))
        print("=" * 70)

        # ----- (4) CONNECTED UEs -----
        # Derived by counting the UE IDs present in the indication.
        # Each UE with active traffic appears in the Style 4 report.
        print("\n  [CONNECTED UEs]  {} active UE(s) in the cell".format(
            num_connected_ues))

        if num_connected_ues == 0:
            print("  (no connected UEs — no measurement data)")
            print("-" * 70)
            return

        # ----- Iterate over each reported UE -----
        for ue_id, ue_data in ue_meas.items():
            metrics = ue_data.get("measData", {})

            print("\n  ── UE ID: {} ──".format(ue_id))

            # ----- (1) PUSCH received-power estimate at the DU -----
            # The DU provider uses the legacy KPM label "RSRP" for its
            # pusch_rsrp_db field. It is not the downlink RSRP of the cell.
            # The dBm value is a local reference conversion, not calibration.
            current_pusch_power = ''
            pusch_power_values = metrics.get("RSRP", [])
            if pusch_power_values:
                power_index = pusch_power_values[0]
                if power_index is None or power_index == 0:
                    print("    PUSCH power estimate (DU): (not reported)")
                else:
                    power_dbfs = power_index - 140
                    power_dbm = power_dbfs - self.rx_gain - self.cal_offset
                    self.ue_last_pusch_power[ue_id] = power_dbm
                    current_pusch_power = power_dbm
                    print("    PUSCH power estimate (DU): {} dBm "
                          "(internal reference; raw: {} dBFS, index: {})".format(
                              power_dbm, power_dbfs, power_index))
            else:
                print("    PUSCH power estimate (DU): (not reported)")

            # ----- (2) DL Data Volume (RLC Level) -----
            # DRB.RlcSduTransmittedVolumeDL: in kbits (accumulative per granularity period).
            # Converted to MB.
            current_dl_vol = ''
            dl_vol_values = metrics.get("DRB.RlcSduTransmittedVolumeDL", [])
            if dl_vol_values:
                # sum() because there can be multiple DRBs/entries
                dl_vol_kbits = sum(dl_vol_values)
                dl_vol_mb = dl_vol_kbits / 8 / 1000  # kbits → MB
                # Accumulate historically
                self.ue_cumulative_dl_volume_mb[ue_id] = (
                    self.ue_cumulative_dl_volume_mb.get(ue_id, 0) + dl_vol_mb
                )
                current_dl_vol = dl_vol_mb
                print("    DL Volume (period): {:.3f} MB  |  "
                      "Cumulative: {:.3f} MB".format(
                          dl_vol_mb,
                          self.ue_cumulative_dl_volume_mb[ue_id]))
            else:
                print("    DL Volume: (not reported)")

            # ----- (3) DL Throughput -----
            # DRB.UEThpDl: DL throughput in kbps
            current_thp_dl = ''
            thp_values = metrics.get("DRB.UEThpDl", [])
            if thp_values:
                thp_dl = thp_values[0]
                self.ue_last_thp_dl[ue_id] = thp_dl
                current_thp_dl = thp_dl
                print("    DL Throughput: {} kbps".format(thp_dl))
            else:
                print("    DL Throughput: (not reported)")

            # ----- (5) Timing Advance (nativa) -----
            # Unit: nanoseconds integer reported by the DU.
            # Convert nanoseconds back to microseconds for display.
            current_ta_us = ''
            ta_values = metrics.get("MNC.UE-TimingAdvance", [])
            if ta_values:
                ta_ns = ta_values[0]
                if ta_ns is None:
                    print("    Timing Advance: (no measurement)")
                else:
                    ta_usec = ta_ns / 1000.0
                    current_ta_us = ta_usec
                    print("    Timing Advance: {:.3f} us ({} ns)".format(ta_usec, ta_ns))
            else:
                print("    Timing Advance: (not reported)")

            # ----- Save to CSV file -----
            if self.csv_output:
                import csv
                try:
                    with open(self.csv_output, mode='a', newline='') as f:
                        writer = csv.writer(f)
                        writer.writerow([
                            str(timestamp),
                            self.indication_count,
                            ue_id,
                            current_pusch_power,
                            "{:.6f}".format(current_dl_vol) if isinstance(current_dl_vol, float) else current_dl_vol,
                            current_thp_dl,
                            "{:.3f}".format(current_ta_us) if isinstance(current_ta_us, float) else current_ta_us
                        ])
                except Exception as csv_err:
                    print("    [Warning] Failed to write to CSV: {}".format(csv_err))

            # ----- Publish per-UE state to the SDL -----
            # Se escribe un registro por terminal bajo la clave "ue:<id>".
            # El servidor MCP lo recupera con una lectura atómica del mismo namespace.
            if self.sdl is not None:
                ue_record = {
                    "ue_id": ue_id,
                    "pusch_power_dbm": current_pusch_power if current_pusch_power != '' else None,
                    "dl_volume_mb": current_dl_vol if current_dl_vol != '' else None,
                    "dl_throughput_kbps": current_thp_dl if current_thp_dl != '' else None,
                    "timing_advance_us": current_ta_us if current_ta_us != '' else None,
                    "timestamp": str(timestamp),
                    "indication": self.indication_count,
                }
                try:
                    self.sdl.set(SDL_NAMESPACE,
                                 {"ue:%d" % ue_id: json.dumps(ue_record).encode()})
                except Exception as sdl_err:
                    print("    [SDL] No se pudo publicar el estado del UE {}: {}".format(ue_id, sdl_err))

        # Final report summary
        print("\n  [SUMMARY]")
        print("    Connected UEs: {}".format(num_connected_ues))
        valid_pusch_power = [value for value in self.ue_last_pusch_power.values() if value is not None]
        if valid_pusch_power:
            avg_pusch_power = sum(valid_pusch_power) / len(valid_pusch_power)
            print("    Average PUSCH power estimate: {:.1f} dBm (internal reference)".format(avg_pusch_power))
        total_dl = sum(self.ue_cumulative_dl_volume_mb.values())
        print("    Total Cumulative DL Volume: {:.3f} MB".format(total_dl))
        print("-" * 70)

        # ----- Publish cell-level summary to the SDL -----
        if self.sdl is not None:
            cell_summary = {
                "connected_ues": num_connected_ues,
                "avg_pusch_power_dbm": round(avg_pusch_power, 1) if valid_pusch_power else None,
                "total_dl_volume_mb": round(total_dl, 3),
                "timestamp": str(timestamp),
                "indication": self.indication_count,
            }
            try:
                self.sdl.set(SDL_NAMESPACE,
                             {"cell_summary": json.dumps(cell_summary).encode()})
            except Exception as sdl_err:
                print("    [SDL] No se pudo publicar el resumen de celda: {}".format(sdl_err))

    # =====================================================================
    # START FUNCTION: Runs in a separate thread
    # =====================================================================
    @xAppBase.start_function
    def start(self, e2_node_id, report_period, granul_period):
        """
        xApp entry point. The @xAppBase.start_function decorator:
          1. Runs this function in a separate thread.
          2. Calls self._run() in the main thread (the RMR loop that receives
             and dispatches RIC_INDICATION to callbacks).

        This function configures the KPM subscriptions and returns.
        The RMR loop handles the rest.
        """

        # Metrics to receive from the DU per connected UE.
        metric_names = [
            "RSRP",                             # Alias KPM del proveedor para pusch_rsrp_db
            "DRB.RlcSduTransmittedVolumeDL",    # (2) DL Volume (RLC level)
            "DRB.UEThpDl",                      # (3) DL Throughput
            "MNC.UE-TimingAdvance",             # (5) Timing Advance (nativa)
        ]

        # ---- KPM STYLE 4 SUBSCRIPTION ----
        # We use Style 4 because:
        #   - It reports metrics per connected UE
        #   - It supports multiple metrics simultaneously
        #   - It includes UE IDs in the response (allowing counting UEs)
        #   - It uses matching conditions to filter UEs (we use a dummy
        #     condition that is always true -> all UEs)

        # Filtering condition: ul-rSRP < 1000 (always true -> all UEs).
        matching_ue_conds = [{
            'testCondInfo': {
                'testType': ('ul-rSRP', 'true'),
                'testExpr': 'lessthan',
                'testValue': ('valueInt', 1000)
            }
        }]

        print("=" * 70)
        print("  5G NETWORK MONITOR xApp")
        print("=" * 70)
        print("  E2 Node:         {}".format(e2_node_id))
        print("  Report period:   {} ms".format(report_period))
        print("  Granul. period:  {} ms".format(granul_period))
        print("  KPM Style:       4 (per-UE with conditions)")
        display_metric_names = [
            "PUSCH power estimate (KPM alias: RSRP)",
            "DRB.RlcSduTransmittedVolumeDL",
            "DRB.UEThpDl",
            "MNC.UE-TimingAdvance",
        ]
        print("  Metrics:         {}".format(", ".join(display_metric_names)))
        print("")
        print("  NOTES on metrics:")
        print("    - Timing Advance (TA): MNC.UE-TimingAdvance expuesta nativamente por la gNB")
        print("    - Potencia PUSCH: el alias KPM RSRP procede de pusch_rsrp_db; no es RSRP DL")
        print("    - SDAP Volume: RLC (DRB.RlcSduTransmittedVolumeDL) usado como proxy")
        print("    - Connected UEs: Derivado del conteo de UE IDs en cada reporte")
        print("=" * 70)
        print("  Waiting for indications...\n")

        # Create subscription. This:
        #   1. Encodes EventTrigger (reporting period) in ASN.1
        #   2. Encodes ActionDefinition (metrics, conditions) in ASN.1
        #   3. Sends REST POST to submgr with the Subscription Request
        #   4. Receives SubscriptionId and E2EventInstanceId
        #   5. Registers callback for indications of this subscription
        self.e2sm_kpm.subscribe_report_service_style_4(
            e2_node_id,
            report_period,          # how often the DU sends a KPM report (ms)
            matching_ue_conds,      # UE filtering conditions
            metric_names,           # requested metrics
            granul_period,          # measurement granularity period (ms)
            self.on_kpm_indication  # callback to process indications
        )


# =========================================================================
# ENTRY POINT: Argument parsing and startup
# =========================================================================
if __name__ == '__main__':
    parser = argparse.ArgumentParser(
        description='5G Network Monitor xApp (PUSCH power, DL volume, UEs)')

    # -- xApp network parameters --
    # Each xApp needs unique ports if running multiple simultaneously.
    # http_server_port is used to receive REST responses from submgr.
    # rmr_port is used to receive RMR messages (RIC_INDICATION).
    parser.add_argument("--config", type=str, default='',
                        help="Path to configuration file (optional)")
    parser.add_argument("--http_server_port", type=int, default=8093,
                        help="HTTP port of the xApp (must be unique)")
    parser.add_argument("--rmr_port", type=int, default=4563,
                        help="RMR port of the xApp (must be unique)")

    # -- E2 Node parameters --
    # e2_node_id identifies the E2 Node (gNB/DU) to subscribe to.
    parser.add_argument("--e2_node_id", type=str,
                        default='gnbd_001_001_00019b_0',
                        help="E2 Node ID (DU)")

    # -- RAN Function parameters --
    # ran_func_id=2 corresponds to E2SM-KPM in srsRAN.
    parser.add_argument("--ran_func_id", type=int, default=2,
                        help="RAN Function ID (2=KPM, 3=RC, 4=CCC)")

    # -- Periodicity parameters --
    parser.add_argument("--report_period", type=int, default=1000,
                        help="KPM report period in ms")
    parser.add_argument("--granul_period", type=int, default=1000,
                        help="Measurement granularity period in ms")

    # -- USRP Calibration parameters --
    parser.add_argument("--rx_gain", type=int, default=45,
                        help="USRP RX gain used for the PUSCH-power reference conversion")
    parser.add_argument("--cal_offset", type=int, default=35,
                        help="Reference offset for the PUSCH-power dBm conversion; not an absolute calibration")

    # -- Telemetry Logging parameters --
    parser.add_argument("--csv_output", type=str, default='network_telemetry_log.csv',
                        help="CSV file path to save metrics (blank to disable)")

    args = parser.parse_args()

    # ---- Create xApp instance ----
    myXapp = NetworkMonitorXapp(args.config, args.http_server_port,
                                args.rmr_port, args.rx_gain, args.cal_offset, args.csv_output)

    # Configure RAN Function ID for the KPM module
    myXapp.e2sm_kpm.set_ran_func_id(args.ran_func_id)

    # ---- Register shutdown signals ----
    signal.signal(signal.SIGQUIT, myXapp.signal_handler)
    signal.signal(signal.SIGTERM, myXapp.signal_handler)
    signal.signal(signal.SIGINT, myXapp.signal_handler)

    # ---- Start xApp ----
    myXapp.start(args.e2_node_id, args.report_period, args.granul_period)
