#!/usr/bin/env python3
"""Broker ZMQ de un UE con retardo simétrico DL/UL expresado en muestras."""

from __future__ import annotations

import argparse
import signal

from gnuradio import blocks, gr, zeromq


class SingleUeDelayBroker(gr.top_block):
    def __init__(self, delay_samples: int) -> None:
        super().__init__("Single UE symmetric delay broker")
        itemsize = gr.sizeof_gr_complex

        # DU TX is a REP server; the broker requests each downlink sample block.
        du_dl = zeromq.req_source(
            itemsize, 1, "tcp://127.0.0.2:2000", 100, False, -1, False
        )
        dl_delay = blocks.delay(itemsize, delay_samples)
        # UE RX is a REQ client; the broker replies with delayed downlink samples.
        ue_dl = zeromq.rep_sink(
            itemsize, 1, "tcp://127.0.0.3:2000", 100, False, -1, True
        )

        # UE TX is a REP server; the broker requests each uplink sample block.
        ue_ul = zeromq.req_source(
            itemsize, 1, "tcp://127.0.0.3:2001", 100, False, -1, False
        )
        ul_delay = blocks.delay(itemsize, delay_samples)
        # DU RX is a REQ client; the broker replies with delayed uplink samples.
        du_ul = zeromq.rep_sink(
            itemsize, 1, "tcp://127.0.0.2:2001", 100, False, -1, True
        )

        self.connect(du_dl, dl_delay, ue_dl)
        self.connect(ue_ul, ul_delay, du_ul)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--delay-samples", type=int, required=True)
    args = parser.parse_args()
    if args.delay_samples < 0:
        parser.error("--delay-samples debe ser no negativo")

    broker = SingleUeDelayBroker(args.delay_samples)

    def stop(_signum: int, _frame: object) -> None:
        broker.stop()
        broker.wait()
        raise SystemExit(0)

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    print(f"Broker activo: {args.delay_samples} muestras por sentido", flush=True)
    broker.start()
    signal.pause()


if __name__ == "__main__":
    main()
