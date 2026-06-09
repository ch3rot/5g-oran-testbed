# MainProject — 5G O-RAN Testbed

End-to-end 5G testbed with O-RAN split architecture (CU-CP + CU-UP + DU),
Open5GS core, Near-RT RIC, and xApp for KPM telemetry. All running on a single
host using ZeroMQ as the virtual RF layer.

---

## Folder structure

```
MainProject/
├── .env.example                ← Template for local srsRAN binary paths
├── .env                        ← Local binary paths (git-ignored, optional)
├── shared/
│   ├── open5gs/                ← Open5GS 5GC Docker setup
│   ├── ric/                    ← Near-RT RIC Docker setup (O-RAN SC)
│   ├── config/                 ← Shared configurations (srscu.yaml)
│   └── scripts/
│       ├── 01_start_core.sh    ← Start Open5GS (takes subscribers.csv as arg)
│       ├── 02_start_ric.sh     ← Start RIC
│       ├── 03_start_cu.sh      ← Start combined CU (shared across scenarios)
│       ├── stop_all.sh         ← Stop everything
│       └── traffic/
│           ├── iperf_dl.sh     ← DL traffic test
│           └── iperf_ul.sh     ← UL traffic test
└── scenario_1ue/
    ├── subscribers.csv         ← UE credentials (auto-loaded by Open5GS)
    ├── config/                 ← srsdu / ue1 configs
    └── scripts/
        ├── 05_start_du.sh      ← Start DU
        ├── 06_setup_netns.sh   ← one-time netns creation
        ├── 07_start_ue1.sh     ← Start srsUE
        └── 08_start_xapp.sh    ← Start custom xApp
```

---

## Configuration & Prerequisites

By default, the simulation launch scripts expect the srsRAN binaries (`srscucp`, `srscuup`, `srsdu`, `srsue`) to be installed system-wide and available in the system `$PATH` (e.g. in `/usr/local/bin`).

If you are developing locally and want to use binaries compiled in a custom directory (without installing them system-wide):
1. Copy `.env.example` to `.env`:
   ```bash
   cp .env.example .env
   ```
2. Edit `.env` and uncomment/modify the paths pointing to your local builds.

The `.env` file is git-ignored to prevent machine-specific paths from being committed.

---

## Execution order — scenario_1ue

Open **one terminal per component** and run in this order:

| Step | Script | Wait for |
|------|--------|----------|
| 1 | `shared/scripts/01_start_core.sh scenario_1ue/subscribers.csv` | Container healthy (WebUI at :9999) |
| 2 | `shared/scripts/02_start_ric.sh` | All RIC containers up |
| 3 | `shared/scripts/03_start_cu.sh` | `N2 setup successful` + `AMF connected` |
| 4 | `scenario_1ue/scripts/05_start_du.sh` | `F1 Setup Response` + `E2 Setup Response` |
| 5 | `scenario_1ue/scripts/06_setup_netns.sh` | (one-time, instant) |
| 6 | `scenario_1ue/scripts/07_start_ue1.sh` | `PDU Session Establishment successful` |
| 7 | `scenario_1ue/scripts/08_start_xapp.sh` | Per-UE metric output appears |

After UE attaches (step 6), add routing once:
```bash
sudo ip ro add 10.45.0.0/16 via 10.53.1.2
sudo ip netns exec ue1 ip route add default via 10.45.1.1 dev tun_srsue
```

---

## Traffic tests

```bash
# Downlink (network → UE), 60s, 10 Mbps
shared/scripts/traffic/iperf_dl.sh ue1 60 10M

# Uplink (UE → network), 60s, 5 Mbps
shared/scripts/traffic/iperf_ul.sh ue1 60 5M
```

---

## Stop everything

```bash
shared/scripts/stop_all.sh
```

---

## Adding a new scenario

1. Copy `scenario_1ue/` → `scenario_Xue/`
2. Add UE rows to the new `subscribers.csv`
3. Add UE config files (`ue2.conf`, `ue3.conf`, …) with unique IMSI, ZMQ ports, netns
4. Update `06_setup_netns.sh` to create ue2, ue3, …
5. For 2+ UEs: install GNU Radio and use the ZMQ broker (see srsRAN docs)

---

## Key networking addresses

| Component | Address |
|-----------|---------|
| Open5GS AMF (NGAP) | `10.53.1.2:38412` |
| Open5GS WebUI | `http://localhost:9999` |
| RIC e2term | `127.0.0.1:36421` (SCTP) |
| RIC submgr | `10.0.2.13:8088` |
| UE PDU session subnet | `10.45.1.0/24` |
| UE1 static IP | `10.45.1.2` |
