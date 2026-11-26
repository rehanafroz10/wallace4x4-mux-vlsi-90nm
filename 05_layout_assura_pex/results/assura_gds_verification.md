# Assura GDS Signoff Verification & Reusable 4×4 IP Summary

## 1. Direct GDSII Verification via Cadence Assura 4.1 (`drc.rul`, `extract.rul`, `compare.rul`)
Verified directly on GDSII streams (`?inputLayout ("GDS2" ...)`) via `scripts/run_assura_gds_verify.sh`:

| Target GDS | Source | Assura DRC | Assura LVS | Matched Details |
|---|---|---:|---|---|
| `inv.gds` | `wallace4x4_lib/inv` (`strmout`) | **0 errors** | **Schematic and Layout Match** | `4/4` nets, `4/4` pins, `2/2` MOS |
| `fa_tg.gds` | `wallace4x4_lib/fa_tg` (`strmout`) | **0 errors** | **Schematic and Layout Match** | `12/12` nets, `7/7` pins, `20/20` MOS |
| `wallace4x4_mux_signoff.gds` | Innovus PnR + `soce_gds.map` + `gsclib090` GDS | **0 errors** | **Schematic and Layout Match** | `56/56` stdcells (`MX2X1`, `CLKXOR2X1`, `INVXL`, `XOR2XL`, `AOI2BB1X1`, `AND2X1`, `AND2XL`), `66/66` nets, `18/18` pins (`A[3:0]`, `B[3:0]`, `P[7:0]`, `VDD`, `VSS`) |

## 2. Final Innovus 21.15 PnR Metrics (`wallace4x4_mux`, `gsclib090`)
- **Area:** Logic Stdcell = `320.926 µm²`, Core = `496.526 µm²` (`64.634%` pure gate density; `100%` with `FILL1/2/4/8`), Die = `890.114 µm²`
- **Power Grid:** Core Ring `Metal5` (H, `0.8 µm`) / `Metal4` (V, `0.8 µm`), Vertical Stripes `Metal4` (`0.4 µm`), `sroute` M1–M5, Metal5 `VDD`/`VSS` PG pins
- **Routing:** Total routed wirelength = `565.21 µm` (`M1: 26.97`, `M2: 330.89`, `M3: 159.79`, `M4: 34.80`, `M6: 12.76 µm`), Avg `8.5638 µm/net`
- **Timing (`av_slow` OCV, `5.0 ns` vclk):** Arrival = `3.142 ns`, Slack = `+1.358 ns` (MET)
- **Power (`av_slow`, 200 MHz):** Total = `33.29 µW` (`17.96 µW` internal + `13.01 µW` switching + `2.322 µW` leakage)
- **Signoff Checks:** Innovus `verify_drc` = `0` violations, `verifyConnectivity` = `0` problems/warnings

## 3. Reusable 4×4 IP Library (`wallace4x4_ip_lib`) & 8×8 Hierarchical Verification
- **OA Library:** `wallace4x4_ip_lib` (registered in `cds.lib`, attached to `gpdk090`) — `17/17` schematics & symbols pass `schCheck (0 0)`, plus `wallace4x4_mux/layout` (`121` instances, `374` vias, `443` shapes, `829` streamed rects)
- **Hard-Macro Deliverables (`ip_release/wallace4x4_ip/`):** `wallace4x4_mux_signoff.gds`, `wallace4x4_mux.lef`, `wallace4x4_mux.lib`, `wallace8x8_hier.v`
- **8×8 Hierarchical Multiplier (`wallace8x8_hier`):** `4 × wallace4x4_mux` + `15 × fa_mux` + `4 × half_adder`
  - **Virtuoso `schCheck`:** `0 errors, 0 warnings`
  - **Xcelium `xrun` Exhaustive Verification:** **`PASS = 65,536 / 65,536, FAIL = 0`** (`0..255 × 0..255`)
