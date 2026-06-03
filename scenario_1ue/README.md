# scenario_1ue — Single UE simulation

One srsUE connected to a 3-node O-RAN split (CU-CP + CU-UP + DU) via ZeroMQ,
with Open5GS as the 5G core and the Near-RT RIC + xApp collecting KPM metrics.

## Network parameters

| Parameter | Value |
|-----------|-------|
| RAN architecture | O-RAN split: CU-CP + CU-UP + DU |
| RF frontend | ZeroMQ (virtual, no hardware) |
| Band | 3 (FDD) |
| DL ARFCN | 368500 → DL 1842.5 MHz / UL 1747.5 MHz |
| Bandwidth | 20 MHz |
| SCS | 15 kHz |
| PRBs | 106 |
| PLMN | 00101 (MCC=001, MNC=01) |
| TAC | 7 |
| MCS table | QAM64 (DL + UL) |

## UE parameters

| Parameter | Value |
|-----------|-------|
| IMSI | 001010123456780 |
| K | 00112233445566778899aabbccddeeff |
| OPc | 63BFA50EE6523365FF14C1F45F88737D |
| APN | srsapn |
| IP | 10.45.1.2 (static) |
| Netns | ue1 |

## Metrics collected by xApp

| Metric | Source | Notes |
|--------|--------|-------|
| RSRP | KPM (DU) | Synthetic in ZMQ simulation |
| DL throughput | KPM `DRB.UEThpDl` | kbps per UE |
| DL volume | KPM `DRB.RlcSduTransmittedVolumeDL` | RLC level (proxy for SDAP) |
| Active UEs | Derived from KPM Style 4 report | Count of UE IDs per indication |
| Timing Advance | Log parser (`Alvaro-scripts`) | Not available via KPM in srsRAN |
