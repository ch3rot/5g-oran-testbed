#!/usr/bin/env python3
# =============================================================================
# rf_broker.py — GNU Radio Multi-UE RF Channel Broker
# =============================================================================
# Headless script that runs the ZMQ forwarding, summing and channel impairments.
# Run with: python3 rf_broker.py
# =============================================================================

from gnuradio import gr
from gnuradio import blocks
from gnuradio import zeromq
import sys
import signal

class RFBroker(gr.top_block):
    def __init__(self):
        gr.top_block.__init__(self, "Multi-UE RF Broker")

        itemsize = gr.sizeof_gr_complex  # 8 bytes per complex sample (float32 real + float32 imag)
        vlen = 1

        # =====================================================================
        # 1. DOWNLINK PATH (gNodeB DU TX -> UEs RX)
        # =====================================================================
        print("[Broker] Setting up Downlink ZMQ sockets...")
        # ZMQ SUB Source connects to the DU TX publisher
        self.sub_du_tx = zeromq.sub_source(itemsize, vlen, "tcp://127.0.0.2:2000", timeout=100, pass_tags=False, hwm=-1, key="", bind=False)

        # DL Channel UE 1 (Cercano - 750m)
        self.delay_dl_ue1 = blocks.delay(itemsize, 58)
        self.gain_dl_ue1 = blocks.multiply_const_cc(1.0)
        self.pub_ue1_rx = zeromq.pub_sink(itemsize, vlen, "tcp://127.0.0.3:2000", timeout=100, pass_tags=False, hwm=-1, key="", drop_on_hwm=True, bind=True)

        # DL Channel UE 2 (Medio - 1500m)
        self.delay_dl_ue2 = blocks.delay(itemsize, 115)
        self.gain_dl_ue2 = blocks.multiply_const_cc(0.5)
        self.pub_ue2_rx = zeromq.pub_sink(itemsize, vlen, "tcp://127.0.0.4:2000", timeout=100, pass_tags=False, hwm=-1, key="", drop_on_hwm=True, bind=True)

        # DL Channel UE 3 (Lejano - 2250m)
        self.delay_dl_ue3 = blocks.delay(itemsize, 173)
        self.gain_dl_ue3 = blocks.multiply_const_cc(0.2)
        self.pub_ue3_rx = zeromq.pub_sink(itemsize, vlen, "tcp://127.0.0.5:2000", timeout=100, pass_tags=False, hwm=-1, key="", drop_on_hwm=True, bind=True)

        # DL Connections
        self.connect((self.sub_du_tx, 0), (self.delay_dl_ue1, 0), (self.gain_dl_ue1, 0), (self.pub_ue1_rx, 0))
        self.connect((self.sub_du_tx, 0), (self.delay_dl_ue2, 0), (self.gain_dl_ue2, 0), (self.pub_ue2_rx, 0))
        self.connect((self.sub_du_tx, 0), (self.delay_dl_ue3, 0), (self.gain_dl_ue3, 0), (self.pub_ue3_rx, 0))

        # =====================================================================
        # 2. UPLINK PATH (UEs TX -> gNodeB DU RX)
        # =====================================================================
        print("[Broker] Setting up Uplink ZMQ sockets...")
        # ZMQ SUB Sources bind to receive from each UE's TX
        self.sub_ue1_tx = zeromq.sub_source(itemsize, vlen, "tcp://127.0.0.3:2001", timeout=100, pass_tags=False, hwm=-1, key="", bind=True)
        self.sub_ue2_tx = zeromq.sub_source(itemsize, vlen, "tcp://127.0.0.4:2001", timeout=100, pass_tags=False, hwm=-1, key="", bind=True)
        self.sub_ue3_tx = zeromq.sub_source(itemsize, vlen, "tcp://127.0.0.5:2001", timeout=100, pass_tags=False, hwm=-1, key="", bind=True)

        # UL Channel UE 1 (Cercano)
        self.delay_ul_ue1 = blocks.delay(itemsize, 58)
        self.gain_ul_ue1 = blocks.multiply_const_cc(1.0)

        # UL Channel UE 2 (Medio)
        self.delay_ul_ue2 = blocks.delay(itemsize, 115)
        self.gain_ul_ue2 = blocks.multiply_const_cc(0.5)

        # UL Channel UE 3 (Lejano)
        self.delay_ul_ue3 = blocks.delay(itemsize, 173)
        self.gain_ul_ue3 = blocks.multiply_const_cc(0.2)

        # Summation block (Add)
        self.ul_summer = blocks.add_cc(vlen)

        # ZMQ PUB Sink connects to the DU RX subscriber
        self.pub_du_rx = zeromq.pub_sink(itemsize, vlen, "tcp://127.0.0.2:2001", timeout=100, pass_tags=False, hwm=-1, key="", drop_on_hwm=True, bind=False)

        # UL Connections
        self.connect((self.sub_ue1_tx, 0), (self.delay_ul_ue1, 0), (self.gain_ul_ue1, 0), (self.ul_summer, 0))
        self.connect((self.sub_ue2_tx, 0), (self.delay_ul_ue2, 0), (self.gain_ul_ue2, 0), (self.ul_summer, 1))
        self.connect((self.sub_ue3_tx, 0), (self.delay_ul_ue3, 0), (self.gain_ul_ue3, 0), (self.ul_summer, 2))
        self.connect((self.ul_summer, 0), (self.pub_du_rx, 0))

        print("[Broker] GNU Radio flowgraph initialized successfully.")

def main():
    tb = RFBroker()

    def signal_handler(sig, frame):
        print("\n[Broker] Stopping GNU Radio flowgraph...")
        tb.stop()
        tb.wait()
        print("[Broker] Stopped. Exiting.")
        sys.exit(0)

    signal.signal(signal.SIGINT, signal_handler)
    signal.signal(signal.SIGTERM, signal_handler)

    print("[Broker] Starting GNU Radio flowgraph...")
    tb.start()
    print("[Broker] Flowgraph running. Press Ctrl+C to stop.")
    
    # Keep main thread alive
    signal.pause()

if __name__ == '__main__':
    main()
