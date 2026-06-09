#!/usr/bin/env python3
# =============================================================================
# network_monitor_xapp_v2.py — 5G Network Monitor xApp via E2SM-KPM + TA
# =============================================================================
#
# This xApp subscribes to the DU E2 Node (srsdu or monolithic gNB) to
# obtain network metrics through the E2SM-KPM (Key Performance Measurement)
# service and integrates a real-time reader for the DU log to estimate the
# Timing Advance (TA), addressing the lack of native support in KPM.
#
# =============================================================================

import time
import datetime
import argparse
import signal
import os
import re
import threading
from lib.xAppBase import xAppBase


# =============================================================================
# DU LOG TAILING AND PROCESSING THREAD (srsdu)
# =============================================================================
class DuLogTailer(threading.Thread):
    """
    Background thread in charge of tailing and parsing /tmp/du.log
    to extract and maintain the Timing Advance per UE.
    """
    def __init__(self, log_path, xapp):
        super().__init__()
        self.log_path = log_path
        self.xapp = xapp
        self.daemon = True
        self.running = True
        
        # Internal simulator state mappings
        self.rnti_to_ue = {}      # Maps hexadecimal RNTI (str) -> decimal UE ID (int)
        self.rnti_last_ta = {}    # Maps hexadecimal RNTI (str) -> Last TA (int)

    def run(self):
        print("[TA-Tailer] DU log tailing thread active (file: {})...".format(self.log_path))
        
        while self.running:
            # Wait for the log file to exist
            if not os.path.exists(self.log_path):
                time.sleep(0.5)
                continue
                
            try:
                current_ino = os.stat(self.log_path).st_ino
                with open(self.log_path, 'r', errors='ignore') as f:
                    # Start from the beginning (offset 0) to reconstruct TA/RNTI history
                    f.seek(0)
                    last_position = f.tell()
                    
                    while self.running:
                        # Check if the file was recreated, deleted or truncated
                        if not os.path.exists(self.log_path):
                            break
                            
                        try:
                            stat_res = os.stat(self.log_path)
                            if stat_res.st_ino != current_ino or stat_res.st_size < last_position:
                                print("[TA-Tailer] Log file was rotated, recreated or truncated. Reopening...")
                                break
                        except OSError:
                            time.sleep(0.1)
                            continue
                            
                        line = f.readline()
                        if not line:
                            time.sleep(0.1)
                            continue
                            
                        last_position = f.tell()
                        self.parse_line(line)
            except Exception as e:
                print("[TA-Tailer] Error reading log file: {}. Retrying...".format(e))
                time.sleep(1.0)

    def parse_line(self, line):
        # 1. Detect and index RNTI <-> UE associations
        # Example: "ue=0 rnti=0x4601 proc=\"UE Create\""
        ue_match = re.search(r"\bue=(\d+)\b", line)
        rnti_match = re.search(r"\brnti=(0x[0-9a-fA-F]+)\b", line)
        
        if ue_match and rnti_match:
            ue_id = int(ue_match.group(1))
            rnti = rnti_match.group(1).lower()
            self.rnti_to_ue[rnti] = ue_id
            
            # If we already captured a TA for this RNTI in the RAR, propagate it to the UE ID
            if rnti in self.rnti_last_ta:
                self.update_ue_ta(ue_id, self.rnti_last_ta[rnti])
                
        # 2. Capture initial TA from RAR PDSCH (PRACH)
        # Example: "... RAR PDSCH: ... tc-rnti=0x4608 ... ta=10"
        if "RAR PDSCH" in line:
            tc_rnti_match = re.search(r"\btc-rnti=(0x[0-9a-fA-F]+)\b", line)
            ta_match = re.search(r"\bta=(\d+)\b", line)
            if tc_rnti_match and ta_match:
                rnti = tc_rnti_match.group(1).lower()
                ta_val = int(ta_match.group(1))
                self.rnti_last_ta[rnti] = ta_val
                
                # If we already know the UE ID for this RNTI, update it
                if rnti in self.rnti_to_ue:
                    self.update_ue_ta(self.rnti_to_ue[rnti], ta_val)
                    
        # 3. Capture TA adjustment commands (MAC CE)
        # Example: "DL PDU: ue=0 rnti=0x4601 size=149: TA_CMD: tag_id=0, ta_cmd=30"
        elif "TA_CMD" in line or "ta_cmd=" in line:
            ta_cmd_match = re.search(r"\bta_cmd=(\d+)\b", line)
            if ta_cmd_match:
                ta_cmd = int(ta_cmd_match.group(1))
                ue_id = None
                if ue_match:
                    ue_id = int(ue_match.group(1))
                elif rnti_match:
                    rnti = rnti_match.group(1).lower()
                    ue_id = self.rnti_to_ue.get(rnti)
                    
                if ue_id is not None:
                    self.apply_ta_cmd(ue_id, ta_cmd)

    def update_ue_ta(self, ue_id, ta_val):
        # In 5G NR (for mu=0, 15 kHz SCS), N_TA = TA * 16 * 64 = TA * 1024
        nta = ta_val * 1024
        self.save_metrics(ue_id, ta_val, nta)

    def apply_ta_cmd(self, ue_id, ta_cmd):
        # Accumulative MAC CE adjustment: N_TA,new = N_TA,old + (ta_cmd - 31) * 16 * 64
        # Note: Since self.xapp.ue_ta stores the float TA (where N_TA = TA * 1024),
        # we can reconstruct the old N_TA, calculate the new N_TA, and update.
        ta_old = self.xapp.ue_ta.get(ue_id, 0.0)
        nta_old = ta_old * 1024
        nta_new = nta_old + (ta_cmd - 31) * 1024
        if nta_new < 0:
            nta_new = 0
        ta_new = nta_new / 1024.0
        self.save_metrics(ue_id, ta_new, nta_new)

    def save_metrics(self, ue_id, ta, nta):
        self.xapp.ue_ta[ue_id] = ta


# =============================================================================
# MAIN xApp CLASS
# =============================================================================
class NetworkMonitorXapp(xAppBase):
    def __init__(self, config, http_server_port, rmr_port, du_log_path='/tmp/du.log'):
        super().__init__(config, http_server_port, rmr_port)

        # ---- Internal state (KPM KPIs) ----
        self.ue_cumulative_dl_volume_mb = {}
        self.ue_last_rsrp = {}
        self.ue_last_thp_dl = {}
        self.indication_count = 0

        # ---- Logs and Timing Advance state ----
        self.du_log_path = du_log_path
        self.ue_ta = {}

        # Start background log tailer
        self.tailer = DuLogTailer(self.du_log_path, self)
        self.tailer.start()

    # =====================================================================
    # CALLBACK: Invoked whenever a RIC_INDICATION is received from the DU
    # =====================================================================
    def on_kpm_indication(self, e2_agent_id, subscription_id,
                           indication_hdr, indication_msg):
        self.indication_count += 1

        # --- Decode KPM header (Timestamp) ---
        hdr_info = self.e2sm_kpm.extract_hdr_info(indication_hdr)
        timestamp = hdr_info['colletStartTime']

        # --- Decode measurement message ---
        meas_data = self.e2sm_kpm.extract_meas_data(indication_msg)

        # --- Process metrics per UE (Style 4) ---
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

            # ----- (1) Serving Cell RSRP -----
            rsrp_values = metrics.get("RSRP", [])
            if rsrp_values:
                rsrp = rsrp_values[0]
                self.ue_last_rsrp[ue_id] = rsrp
                print("    RSRP (serving cell): {}".format(rsrp))
            else:
                print("    RSRP: (not reported in this indication)")

            # ----- (2) DL Data Volume (RLC Level) -----
            dl_vol_values = metrics.get("DRB.RlcSduTransmittedVolumeDL", [])
            if dl_vol_values:
                dl_vol_kbits = sum(dl_vol_values)
                dl_vol_mb = dl_vol_kbits / 8 / 1000  # kbits → MB
                self.ue_cumulative_dl_volume_mb[ue_id] = (
                    self.ue_cumulative_dl_volume_mb.get(ue_id, 0) + dl_vol_mb
                )
                print("    DL Volume (period): {:.3f} MB  |  "
                      "Cumulative: {:.3f} MB".format(
                          dl_vol_mb,
                          self.ue_cumulative_dl_volume_mb[ue_id]))
            else:
                print("    DL Volume: (not reported)")

            # ----- (3) DL Throughput -----
            thp_values = metrics.get("DRB.UEThpDl", [])
            if thp_values:
                thp_dl = thp_values[0]
                self.ue_last_thp_dl[ue_id] = thp_dl
                print("    DL Throughput: {} kbps".format(thp_dl))
            else:
                print("    DL Throughput: (not reported)")

            # ----- (5) Timing Advance (From Logs) -----
            if ue_id in self.ue_ta:
                print("    Timing Advance (TA):       {:.2f}".format(self.ue_ta[ue_id]))
            else:
                print("    Timing Advance (TA):       (no logging detected for this UE yet)")

        # Final report summary
        print("\n  [SUMMARY]")
        print("    Connected UEs: {}".format(num_connected_ues))
        valid_rsrps = [r for r in self.ue_last_rsrp.values() if r is not None]
        if valid_rsrps:
            avg_rsrp = sum(valid_rsrps) / len(valid_rsrps)
            print("    Average RSRP: {:.1f}".format(avg_rsrp))
        total_dl = sum(self.ue_cumulative_dl_volume_mb.values())
        print("    Total Cumulative DL Volume: {:.3f} MB".format(total_dl))
        print("-" * 70)

    # =====================================================================
    # START FUNCTION: Runs in a separate thread
    # =====================================================================
    @xAppBase.start_function
    def start(self, e2_node_id, report_period, granul_period):
        metric_names = [
            "RSRP",
            "DRB.RlcSduTransmittedVolumeDL",
            "DRB.UEThpDl",
        ]

        matching_ue_conds = [{
            'testCondInfo': {
                'testType': ('ul-rSRP', 'true'),
                'testExpr': 'lessthan',
                'testValue': ('valueInt', 1000)
            }
        }]

        print("=" * 70)
        print("  5G NETWORK MONITOR xApp (v2 with Timing Advance)")
        print("=" * 70)
        print("  E2 Node:         {}".format(e2_node_id))
        print("  Report period:   {} ms".format(report_period))
        print("  Granul. period:  {} ms".format(granul_period))
        print("  KPM Style:       4 (per-UE with conditions)")
        print("  KPM Metrics:     {}".format(", ".join(metric_names)))
        print("  Log Metrics:     TA")
        print("  Log File:        {}".format(self.du_log_path))
        print("=" * 70)
        print("  Waiting for indications and logs...\n")

        self.e2sm_kpm.subscribe_report_service_style_4(
            e2_node_id,
            report_period,
            matching_ue_conds,
            metric_names,
            granul_period,
            self.on_kpm_indication
        )


# =========================================================================
# ENTRY POINT
# =========================================================================
if __name__ == '__main__':
    parser = argparse.ArgumentParser(
        description='5G Network Monitor xApp v2 (with TA metrics)')

    parser.add_argument("--config", type=str, default='',
                        help="Path to configuration file (optional)")
    parser.add_argument("--http_server_port", type=int, default=8093,
                        help="HTTP port of the xApp (must be unique)")
    parser.add_argument("--rmr_port", type=int, default=4563,
                        help="RMR port of the xApp (must be unique)")
    parser.add_argument("--e2_node_id", type=str,
                        default='gnbd_001_001_00019b_0',
                        help="E2 Node ID (DU)")
    parser.add_argument("--ran_func_id", type=int, default=2,
                        help="RAN Function ID (2=KPM)")
    parser.add_argument("--report_period", type=int, default=1000,
                        help="KPM report period in ms")
    parser.add_argument("--granul_period", type=int, default=1000,
                        help="Measurement granularity period in ms")
    parser.add_argument("--du_log", type=str, default='/tmp/du.log',
                        help="Path to DU (srsdu) log file")

    args = parser.parse_args()

    # Instantiate the xApp
    myXapp = NetworkMonitorXapp(args.config, args.http_server_port,
                                args.rmr_port, args.du_log)

    myXapp.e2sm_kpm.set_ran_func_id(args.ran_func_id)

    # Capture stop signals
    signal.signal(signal.SIGQUIT, myXapp.signal_handler)
    signal.signal(signal.SIGTERM, myXapp.signal_handler)
    signal.signal(signal.SIGINT, myXapp.signal_handler)

    # Start
    myXapp.start(args.e2_node_id, args.report_period, args.granul_period)
