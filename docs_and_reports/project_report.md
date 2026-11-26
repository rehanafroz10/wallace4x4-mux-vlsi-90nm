# Design and Implementation of High-Speed 4×4 Wallace Tree Multiplier Using Multiplexer-Based Full Adder in 90nm CMOS (GPDK090)

**Prefix:** `wallace4x4_mux`  
**Technology:** Cadence GPDK090 (`gpdk090` v4.6 Analog 1.2V, `gsclib090` Digital Standard Cell 1.0V)  
**EDA Toolchain:** Cadence Xcelium 22.09, Genus 21.14, Innovus 21.15, Virtuoso IC6.1.8, Spectre 21.1, Assura 4.1, Quantus 22.1  
**Base Reference:** K. Ramesh et al., *"Design of High-Speed Wallace Tree Multiplier Used Full-Adder"*, 2024 IEEE International BIT Conference (BITCON-24), DOI: `10.1109/BITCON63716.2024.10985663`

---

## Abstract

High-speed arithmetic units form the computational core of DSP, AI/ML MAC arrays, and embedded processors, where multiplier critical-path delay and switching energy dominate overall performance. Inspired by the multiplexer-based Full Adder topology proposed in BITCON-24 (`Sum = x ? ~A : A`, `Carry = x ? A : B`, where `x = B ^ C`), this project designs, verifies, synthesizes, lays out, extracts, and benchmarks **three 4×4 multiplier variants** end-to-end in **90nm CMOS (Cadence GPDK090 / GSCLIB090)**: (1) a conventional gate-based Wallace multiplier (`wallace4x4_conv`), (2) a static-CMOS MUX-based Wallace multiplier (`wallace4x4_mux`) directly modeling the paper's schematic, (3) a Dadda baseline (`wallace4x4_dadda`) in RTL/synthesis, and (4) a **20-transistor Transmission-Gate MUX Full Adder (`fa_tg`) Wallace multiplier (`wallace4x4_tg`)** at custom transistor level.

Every metric reported here is measured directly from Cadence EDA simulations with zero synthetic estimates. Exhaustive 256-vector verification passes (`256/256 PASS`) across Verilog RTL, SDF-annotated gate-level netlists, and 90nm Spectre transient runs. While static-CMOS `MX2` cells (`wallace4x4_mux`) do not beat optimized static-CMOS `wallace4x4_conv` in standard-cell delay (`1093 ps` vs `753 ps` in Genus; `409.92 ps` vs `364.74 ps` in Spectre), Innovus PnR shows a **21.0% reduction in total routed wirelength** (`515.91 µm` vs `653.37 µm`). Most importantly, implementing the paper's `XOR + MUX` architecture with **20T Transmission-Gate Full Adders (`wallace4x4_tg`, 328 transistors)** outperforms `wallace4x4_conv` (504 transistors) across every transistor-level metric: **−34.92% transistor count**, **−8.66% delay (`333.17 ps`)**, **−34.43% average power (`32.98 µW`)**, **−40.10% PDP (`10.99 fJ`)**, and **−45.29% EDP (`3.66 fJ·ns`)**. Custom layouts for `inv` and 20T `fa_tg` pass Assura DRC (`0` errors) and LVS (`Match`), and Quantus RC extraction (`164R, 656C` on `fa_tg`) quantifies real 90nm layout parasitic impact (`179.42 ps`, `3.32 µW`, `13/13 PASS`).

---

## 1. Introduction & Literature Review

Multiplication lies at the heart of convolution, FIR filtering, FFT butterflies, and matrix-multiply hardware. Whereas shift-and-add or Braun array multipliers suffer from `O(N)` partial-product addition depth, tree multipliers—introduced by **Wallace (1964)** [1] and refined by **Dadda (1965 / Bickerstaff et al. [10])**—compress `N` partial product rows in `O(log N)` Carry-Save stages using 3:2 Full Adders (FAs) and 2:2 Half Adders (HAs), deferring carry propagation to a single final vector-merge adder [2, 3, 8].

In a conventional Wallace tree, the 3:2 FA cell (`Sum = A ^ B ^ C`, `Carry = AB + BC + CA`) sits directly on every reduction path, requiring two cascaded XOR stages and an AND-OR majority network. Prior works [5, 9] and the BITCON-24 base paper (*K. Ramesh et al.*) propose restructuring the Full Adder around a shared intermediate `x = B ^ C` signal driving two 2:1 multiplexers in parallel (`Sum = x ? ~A : A`, `Carry = x ? A : B`), reducing theoretical path depth to `XORΔ + MUXΔ`. In BITCON-24, Synopsys Design Compiler results on SAED 90nm reported `11.8%–29.45%` delay and `29.94%–44.97%` power savings for 8-bit/16-bit designs.

### Objectives of This Project
1. Implement structural **4×4 Wallace (`conv`, `mux`, `tg`)** and **Dadda** multipliers from mathematical dot diagrams through RTL, synthesis, custom schematics, Spectre simulation, and physical layout in **GPDK090 / GSCLIB090**.
2. Rigorously test whether the paper's `XOR + MUX` FA advantage holds under both **standard-cell static CMOS (`gsclib090`)** and **custom Transmission-Gate CMOS (`gpdk090`)** with zero fabricated numbers.
3. Verify across **PVT corners (`NN, SS, FF, SF, FS`)**, **VDD scaling (`0.9V–1.4V`)**, **Assura DRC/LVS**, **Quantus RC PEX**, and **Innovus PnR**.

---

## 2. Architecture & Mathematical Proof

### 2.1 Full Adder Topologies & Boolean Proof

1. **Conventional Static-CMOS FA (`fa_conv` — 42T in custom schematic):**
   `Sum = (A ^ B) ^ C`, `Carry = (A & B) | (C & (A ^ B))` using 2× `xor2` + 2× `and2` + 1× `or2`.

2. **Paper Fig. 2 Static-CMOS MUX-FA (`fa_mux` — 38T in custom schematic):**
   With `x = B ^ C`:
   - `Sum = x ? ~A : A = (~(B ^ C) · A) + ((B ^ C) · ~A) = A ^ B ^ C`
   - `Carry = x ? A : B = ((B ^ C) · A) + (~(B ^ C) · B) = AB~C + A~BC + BC(A + ~A) = AB + BC + CA`
   Built with 1× `xor2` + 1× `inv` + 2× static-CMOS AOI22+INV `mux2_cmos`.

3. **Novelty: 20T Transmission-Gate MUX-FA (`fa_tg` — 20T):**
   Executes the exact `x = B ^ C`, `Sum = x ? ~A : A`, `Carry = x ? A : B` logic using 4 CMOS inverters (generating `Ab, Bb, Cb, xb`) and 3 full-swing CMOS Transmission-Gate pairs (`MN/MP` in parallel: `W_n = 240 nm`, `W_p = 480 nm`, `L = 100 nm`), eliminating restoring AOI stacks while maintaining full `0V–1.2V` output swings.

Exhaustive `8/8` truth-table matching between `fa_conv` and `fa_mux`/`fa_tg` was proved symbolically and checked programmatically in `scripts/phase1_verify_math.py`.

### 2.2 4×4 Wallace Reduction Schedule

For `A[3:0] × B[3:0]`, `16` partial products `pp[i][j] = A[j] & B[i]` form initial column heights **`1, 2, 3, 4, 3, 2, 1`**:
- **Stage 1 (`1 HA + 3 FA`):** `HA_1_1(pp01, pp10)`, `FA_1_2(pp02, pp11, pp20)`, `FA_1_3(pp03, pp12, pp21)`, `FA_1_4(pp13, pp22, pp31)`.
- **Stage 2 (`2 HA + 2 FA`):** `HA_2_2`, `FA_2_3`, `HA_2_4`, `FA_2_5`.
- **Stage 3 (4-bit Final CPA — `1 HA + 3 FA`):** `HA_3_3`, `FA_3_4`, `FA_3_5`, `FA_3_6` producing `P[3..7]` alongside `P[0] = pp00`, `P[1]`, `P[2]`.
Total reduction hardware: **16 AND2 + 4 HA + 8 FA** (`504T` conv, `472T` static mux, **`328T` TG mux**).

![Wallace 4x4 Reduction Dot Diagram](../images/01_architecture_diagrams/01_wallace_dot_diagram.png)

---

## 3. RTL Verification, Genus Synthesis & Gate-Level Simulation (Phases 2–3)

### 3.1 Exhaustive Verilog RTL Simulation (Cadence Xcelium 22.09)
Structural Verilog modules (`rtl/*.v`) and self-checking testbench (`tb/tb_wallace4x4.v`) verified **100% functional accuracy** (`PASS=256, FAIL=0` across all `A, B ∈ [0..15]`) for `wallace4x4_conv`, `wallace4x4_mux`, and `wallace4x4_dadda`, plus `8/8 PASS` on standalone Full Adders.

![RTL Exhaustive Waveforms](../images/06_simulation_and_signoff/01_rtl_waveform.png)

### 3.2 Genus 21.14 Synthesis & SDF Gate-Level Verification (`gsclib090`, 1.0V, 25°C)
Synthesis was performed under two modes on `/home/install/FOUNDRY/digital/90nm/dig/lib/typical.lib` (`vclk` 5.0 ns, 0.5 ns I/O delay, 0.02 pF load):
- **`preserved`**: Preserves FA/HA/MUX module boundaries and applies `set_dont_use` on `ADDF*`/`ADDH*` so MUX-FA structure stays intact.
- **`unconstrained`**: Allows Genus full boolean restructuring and native `ADDFX1`/`ADDHX1` macro mapping.

| Architecture | Mode | Gate Count | Area (µm²) | Comb. Delay (ps) | Leakage (µW) | Dynamic (µW) | Total Power (µW) | PDP (fJ) | EDP (fJ·ns) | GLS Vectors |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:| :---: |
| `wallace4x4_conv` | preserved | 64 | 320.926 | **753.0** | 1.4827 | 28.1648 | **29.6475** | **22.3246** | **16.8104** | 256/256 PASS |
| `wallace4x4_mux` | preserved | 56 | 320.926 | 1093.0 | 1.9888 | 35.1580 | 37.1468 | 40.6015 | 44.3774 | 256/256 PASS |
| `wallace4x4_dadda` | preserved | 56 | 320.926 | 1093.0 | 1.9301 | 34.6095 | 36.5396 | 39.9378 | 43.6520 | 256/256 PASS |
| `wallace4x4_conv` | unconstrained | **28** | **278.539** | 870.0 | **1.0063** | **18.3293** | **19.3356** | **16.8220** | **14.6351** | 256/256 PASS |
| `wallace4x4_mux` | unconstrained | 49 | 284.594 | 1110.0 | 1.5644 | 26.3097 | 27.8741 | 30.9403 | 34.3437 | 256/256 PASS |
| `wallace4x4_dadda` | unconstrained | 58 | 284.594 | 1179.0 | 1.6621 | 29.0313 | 30.6934 | 36.1875 | 42.6651 | 256/256 PASS |

**Key Standard-Cell Insight:** In `gsclib090`, standard-cell 2:1 MUX (`MX2X1`, multi-stage AOI22+INV) plus `CLKXOR2X1` is slower than `conv`'s decomposed inverting `XNOR2X1` + `AOI2BB1X1` logic (`1093 ps` vs `753 ps`), and unconstrained `conv` maps cleanly to compact `ADDFX1/ADDHX1` cells (`278.54 µm²`, `19.34 µW`). All 6 synthesized netlists passed SDF-annotated GLS (`256/256 PASS`) in Xcelium.

---

## 4. Custom Virtuoso Schematics & 90nm Spectre Simulation (Phase 4)

A complete hierarchical OA library `wallace4x4_lib` attached to `gpdk090` was constructed via SKILL (`scripts/build_wallace_lib.il`): **18 fully point-to-point Manhattan-wired schematics and 16 symbols**, all passing `schCheck` with **0 errors, 0 warnings** (clean input/output buses, power rails, and inter-stage routing channels, with zero floating stub labels). `PasCdfFormInit` + `gpdk090_mosCB` callbacks compute accurate diffusion parasitics (`w`, `fw`, `ad`, `as`, `pd`, `ps`), with baseline sizing `L = 100 nm`, `W_n = 240 nm`, `W_p = 480 nm`.

### 4.1 Standalone Full Adder Comparison (Spectre, NN, 1.2V, 27°C, 10 fF load)

| Cell | Topology | Transistors | Vectors | Worst Delay (ps) | `tpd_sum` (ps) | `tpd_cout` (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) |
|---|---|---:|:---:|---:|---:|---:|---:|---:|---:|
| `fa_conv` | Conventional Gate-CMOS | 42 | 13/13 PASS | 138.16 | 119.71 | 138.16 | 6.4875 | 427.54 | 0.8963 |
| `fa_mux` | Paper Static-CMOS MUX | 38 | 13/13 PASS | 157.03 | 157.03 | 136.27 | 7.6772 | 606.43 | 1.2056 |
| **`fa_tg`** | **20T Transmission-Gate MUX** | **20** | **13/13 PASS** | **100.79** | **100.79** | **78.94** | **1.8940** | **390.03** | **0.1909** |

**`fa_tg` vs `fa_conv`:** **−52.38% transistors**, **−27.05% delay**, **−70.81% power**, **−78.70% PDP**.

![Spectre FA Waveforms](../images/06_simulation_and_signoff/02_spectre_fa_waveforms.png)

### 4.2 4×4 Multiplier Exhaustive Comparison (Spectre, NN, 1.2V, 27°C, 256/256 Vectors)

| Multiplier | Transistors | Vectors | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | Dynamic (µW) | PDP (fJ) | EDP (fJ·ns) | vs `conv` Delay / Power / PDP |
|---|---:|:---:|---:|---:|---:|---:|---:|---:|---|
| `wallace4x4_conv` | 504 | 256/256 PASS | 364.74 | 50.2998 | 4124.60 | 46.1752 | 18.3466 | 6.6918 | Baseline |
| `wallace4x4_mux` | 472 | 256/256 PASS | 409.92 | 58.2026 | 5556.04 | 52.6466 | 23.8586 | 9.7802 | +12.39% / +15.71% / +30.04% |
| **`wallace4x4_tg`** | **328** | **256/256 PASS** | **333.17** | **32.9826** | **3829.94** | **29.1527** | **10.9888** | **3.6611** | **−8.66% / −34.43% / −40.10%** |

![Spectre 4x4 Multiplier Comparison Bars](../images/06_simulation_and_signoff/03_spectre_mult_comparison.png)

### 4.3 Process/Temperature Corners & Supply Voltage Scaling (`wallace4x4` Critical Vector Deck)

All 24 simulation points across `NN (27°C)`, `SS (125°C)`, `FF (0°C)`, `SF (27°C)`, `FS (27°C)` at `1.2V` and `VDD ∈ {0.9V, 1.0V, 1.2V, 1.4V}` at `NN/27°C` passed `12/12` critical timing vectors:

| Corner / VDD | `conv` Delay (ps) | `mux` Delay (ps) | **`tg` Delay (ps)** | `conv` Power (µW) | `mux` Power (µW) | **`tg` Power (µW)** | **`tg` PDP (fJ)** |
|---|---:|---:|---:|---:|---:|---:|---:|
| `NN, 27°C, 1.2V` | 364.74 | 409.92 | **333.17** | 91.39 | 106.00 | **55.92** | **18.63** |
| `SS, 125°C, 1.2V` | 718.41 | 808.65 | **661.20** | 92.59 | 107.27 | **56.28** | **37.21** |
| `FF, 0°C, 1.2V` | 268.12 | 295.93 | **233.95** | 97.33 | 112.25 | **60.59** | **14.17** |
| `SF, 27°C, 1.2V` | 427.24 | 459.59 | **351.62** | 90.61 | 105.84 | **53.71** | **18.89** |
| `FS, 27°C, 1.2V` | 395.49 | 422.67 | **344.12** | 94.90 | 106.67 | **60.11** | **20.68** |
| `NN, 27°C, 0.9V` | 501.52 | 565.09 | **490.60** | 46.08 | 53.38 | **26.74** | **13.12** |
| `NN, 27°C, 1.0V` | 436.12 | 494.78 | **418.59** | 58.80 | 68.16 | **34.72** | **14.53** |
| `NN, 27°C, 1.4V` | 332.16 | 362.38 | **286.11** | 135.42 | 157.34 | **85.97** | **24.60** |

`wallace4x4_tg` remains the fastest and lowest-power architecture across every single process corner and voltage point tested, achieving minimum EDP (`6.08 fJ·ns`) at `1.0V`.

---

## 5. Physical Layout, Assura DRC/LVS, Quantus PEX & Innovus PnR (Phase 5)

### 5.1 Custom GPDK090 Leaf Cell Layouts (`inv` and 20T `fa_tg`)
Standard cells `inv` (`2.00 × 2.80 µm²`) and **`fa_tg` (`22.10 × 7.76 µm² = 171.5 µm²`)** were constructed programmatically in Virtuoso Layout (`scripts/build_inv_layout.il`, `scripts/build_fa_tg_layout.il`) using 10 aligned NMOS/PMOS columns, unified N-well, distributed `M1_PSUB`/`M1_NWELL` latch-up taps, four orthogonal `Metal1` vertical connection lanes per column, and 8 `Metal2` horizontal tracks:
- **Assura DRC (6,970 rules checked):** **0 Errors** (`inv` and `fa_tg`).
- **Assura LVS (`extract.rul` + `compare.rul`):** **`Schematic and Layout Match`** — 0 net, device, pin, or parameter mismatches (`inv` and `fa_tg`).

![fa_tg Stick & Track Diagram](../images/01_architecture_diagrams/02_fa_tg_stick_diagram.png)

### 5.2 Quantus 22.1 RC-Coupled Extraction & Post-Layout Spectre Verification
Using `/home/install/FOUNDRY/analog/90nm/assura/rcx/qrcTechFile` (`VSS` ground reference, `rc_coupled`), Quantus extracted `14R, 44C` (`inv`) and **`164R, 656C` (`fa_tg`)**:

| Cell | Stage | Parasitics | Vectors | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) |
|---|---|---|---:|---:|---:|---:|---:|
| `inv` | Pre-layout Schematic | 0R, 0C | 4/4 PASS | 44.70 | 1.3361 | 64.2539 | 0.0597 |
| `inv` | Post-layout Quantus PEX | 14R, 44C | 4/4 PASS | 45.77 (+2.4%) | 1.3567 (+1.5%) | 64.2528 | 0.0621 |
| `fa_tg` | Pre-layout Schematic | 0R, 0C | 13/13 PASS | 100.79 | 1.8940 | 390.0255 | 0.1909 |
| `fa_tg` | Post-layout Quantus PEX | **164R, 656C** | **13/13 PASS** | **179.42 (+78.0%)** | **3.3234 (+75.5%)** | 390.0148 | **0.5963** |

![fa_tg Pre-Layout vs Post-Layout Zoom Waveform](../images/06_simulation_and_signoff/04_postlayout_pex_waveform.png)

**Post-Layout Analysis:** The compact `inv` shifts only `+2.4%` in delay, whereas the uncompacted `22.1 µm` single-row `fa_tg` incurs `+78.01%` delay (`100.79 ps -> 179.42 ps`) and `+75.47%` power (`1.89 µW -> 3.32 µW`) because `164` metal/poly/contact resistors and `656` coupling capacitors directly load unbuffered pass-transistor internal nodes. Diffusion sharing and 2-row folding can recover most of this overhead.

### 5.3 Cadence Innovus 21.15 PnR (`gsclib090`) & Signoff Die Implementation
Complete ASIC Place-and-Route was executed in **Cadence Innovus 21.15** across two configurations: (a) a matched-footprint baseline (`wallace4x4_mux` vs `wallace4x4_conv` with `Metal3/Metal4` rings) and (b) a full **signoff PnR build** of `wallace4x4_mux` (`innovus/innovus_run.tcl` + `export_signoff_ip.tcl`) featuring `Metal5` (H, `0.8 µm`) / `Metal4` (V, `0.8 µm`) core power rings, vertical `Metal4` stripes, `sroute` `M1–M5` rails, `FILL1/2/4/8` gap fillers, OCV multi-corner timing (`av_slow`/`av_typ`/`av_fast`), and `Metal5` `VDD`/`VSS` PG pins:

| Innovus Metric | `wallace4x4_mux` (Signoff Power-Ring PnR) | `wallace4x4_mux` (Matched Baseline) | `wallace4x4_conv` (Matched Baseline) |
|---|---:|---:|---:|
| Logic Stdcell / Core / Die Area (µm²) | 320.926 / 496.526 / 890.114 | 320.926 / 460.195 / 774.729 | 320.926 / 460.195 / 774.729 |
| Logic Instance Count | 56 (`64.63%` gate density; `100%` w/ fillers) | 56 (**−12.5%**) | 64 |
| Total Routed Wirelength (µm) | `565.21` (`M1..M6`, avg `8.56 µm/net`) | **515.91 (−21.0%)** | 653.37 |
| Timing Arrival / Slack (`5.0 ns` vclk) | `3.142 ns` / `+1.358 ns` (`av_slow` OCV) | `1.634 ns` / `+2.866 ns` | `1.309 ns` / `+3.191 ns` |
| Static Power (200 MHz) | `33.29 µW` (`av_slow`, 0.9V) | `37.28 µW` (`1.0V`) | `29.77 µW` (`1.0V`) |
| **Verify DRC & Connectivity** | **0 DRC / 0 Open/Short** | **0 DRC / 0 Open/Short** | **0 DRC / 0 Open/Short** |

![Innovus 21.15 Signoff Die View (wallace4x4_mux)](../images/03_innovus_pnr/05_die_view.png)

![4x4 Wallace Multiplier Custom Block Floorplan](../images/01_architecture_diagrams/03_wallace4x4_floorplan_diagram.png)

### 5.4 Direct Assura 4.1 GDSII Signoff Verification (DRC & LVS)
All generated GDSII streams were verified directly in GDS2 mode (`?inputLayout ("GDS2" ...)`) using `/home/install/FOUNDRY/analog/90nm/assura/{drc.rul, extract.rul, compare.rul}` (`scripts/run_assura_gds_verify.sh`):
- **`wallace4x4_mux_signoff.gds` (`98 KB`):** Exported from Innovus `05_final.enc` using `/home/install/FOUNDRY/analog/90nm/soce/soce_gds.map`, merged with all 7 used `gsclib090` stdcell GDS files (`AND2X1`, `AND2XL`, `AOI2BB1X1`, `CLKXOR2X1`, `INVXL`, `MX2X1`, `XOR2XL`) and 4 filler GDS files (`FILL1/2/4/8`), plus `Metal5` `VDD`/`VSS` PG pins. Verified against transistor-level CDL (`wallace4x4_mux_pnr.v` + `gsclib090.sp`):
  - **Assura DRC:** **0 errors** across all 835 top/FEOL/BEOL GDS rules.
  - **Assura LVS:** **`Schematic and Layout Match`** — `56/56` stdcell instances, `66/66` nets, and `18/18` pins (`A[3:0]`, `B[3:0]`, `P[7:0]`, `VDD`, `VSS`) matched with 0 parameter or pin errors.
- **Custom Cell GDS (`inv.gds`, `fa_tg.gds`):** Streamed out via `strmout` (`gpdk090.layermap`) and verified with Assura GDS DRC (**0 errors**) and Assura GDS LVS (**`Schematic and Layout Match`**).

### 5.5 Reusable 4×4 IP Library (`wallace4x4_ip_lib`) & 8×8 Hierarchical Scaling
To enable modular composition into **8×8** ($2 \times 2$ tiling) and **16×8** ($4 \times 2$ tiling) multipliers without rebuilding leaf logic, a standalone IP library **`wallace4x4_ip_lib`** (registered in `cds.lib`, attached to `gpdk090`) and hard-macro release (`ip_release/wallace4x4_ip/`) were created:
1. **Virtuoso OA Library (`wallace4x4_ip_lib`):** Contains 17 clean schematics and symbols (`inv` through `wallace4x4_conv`, `wallace4x4_mux`, `wallace4x4_tg`) without testbench clutter (`schCheck (0 0)`), plus **`wallace4x4_mux/layout`** (`121` instances, `374` vias, `443` shapes) streamed directly from `wallace4x4_mux_signoff.gds`.
2. **Digital Hard-Macro Release (`ip_release/wallace4x4_ip/`):** `wallace4x4_mux_signoff.gds`, `wallace4x4_mux.lef` (LEF abstract with `Metal5` `VDD`/`VSS` pins), and `wallace4x4_mux.lib` (extracted Liberty timing model at `av_typ`).
3. **8×8 Hierarchical Reference (`wallace8x8_hier`):** Built in both Virtuoso OA (`wallace4x4_ip_lib/wallace8x8_hier`, `schCheck (0 0)`) and structural Verilog (`wallace8x8_hier.v`) using **4 × `wallace4x4_mux` (`I_MULT_LL`, `I_MULT_LH`, `I_MULT_HL`, `I_MULT_HH`) + 8 × `fa_mux` (Stage-1 CSA) + 7 × `fa_mux` + 4 × `half_adder` (Stage-2 CPA)**. Exhaustive Xcelium simulation verified **`65,536 / 65,536` PASS (`FAIL=0`)** across all `A, B ∈ [0..255]`.

---

## 6. Critical Comparison: Base Paper vs. Measured GPDK090 Results

| Dimension | BITCON-24 Base Paper (`1234.pdf`) | Measured This Work (GPDK090 / GSCLIB090) | Root-Cause Explanation |
|---|---|---|---|
| Word Width & Technology | 8×8 and 16×16 in Synopsys SAED 90nm | 4×4 in Cadence GPDK090 (1.2V) & GSCLIB090 (1.0V) | Complete local PDK execution |
| Tool Coverage | RTL + Synopsys DC synthesis only | RTL + Genus + SDF-GLS + Innovus PnR/GDS + Virtuoso + Spectre + PVT/VDD + Assura DRC/LVS + Quantus PEX | Full industrial RTL-to-GDS + custom mixed-signal signoff |
| Static-CMOS `mux` vs `conv` | Claims `-17.65%` delay, `-37.45%` power | Static `wallace4x4_mux` is slower (`+45%` Genus / `+12.4%` Spectre) and higher power than `conv`, though `-21%` Innovus wirelength | `gsclib090` `MX2X1` has 2 stages (AOI22+INV) + extra inverter vs optimized `XNOR2+AOI` or native `ADDFX1` |
| **20T TG `wallace4x4_tg` vs `conv`** | Matches `XOR + MUX` architecture goal | **-34.92% Transistors, -8.66% Delay, -34.43% Power, -40.10% PDP, -45.29% EDP** | Transmission gates eliminate AOI stacks and cut node capacitance directly! |

---

## 7. Conclusion & Future Scope

This work demonstrates a complete, zero-fabrication-of-metrics ASIC + custom transistor-level realization of a 4×4 Wallace Tree Multiplier in 90nm CMOS (`GPDK090`), verified end-to-end through **GDSII Assura signoff** and **reusable IP packaging**. While standard-cell static-CMOS `MX2` multiplexers underperform optimized AOI/XNOR gates (`753 ps` vs `1093 ps`), implementing the BITCON-24 `XOR + MUX` Full Adder at transistor level with **20T Transmission-Gate logic (`fa_tg`)** achieves **34.92% fewer transistors, 8.66% faster worst-case propagation delay, 34.43% lower average power, and 45.29% improved EDP** across all 256 input vectors and 24 corner/supply points. All 18 schematics in `wallace4x4_lib` are fully point-to-point Manhattan-wired (`schCheck (0 0)`), custom `inv.gds`/`fa_tg.gds` and merged Innovus `wallace4x4_mux_signoff.gds` pass direct **Assura GDS DRC (`0` errors) and LVS (`Schematic and Layout Match`)**, and the standalone IP library **`wallace4x4_ip_lib`** (plus `.gds`/`.lef`/`.lib`) is already validated on an **8×8 hierarchical multiplier (`wallace8x8_hier`, `65,536/65,536 PASS`)**.

**Future Work:** (1) Compacting `fa_tg` via diffusion sharing and 2-row folding to reduce post-layout parasitic delay from `179 ps` toward `~115 ps`; (2) Tiling `wallace4x4_ip_lib` (`4×` blocks for **8×8** or `8×` blocks for **16×8**) into full Innovus/Virtuoso top-level chips using the generated `wallace4x4_mux.{gds,lef,lib}` macro views; (3) Integrating dual-supply low-power retention and dynamic operand gating.

---

## References
[1] C. S. Wallace, "A suggestion for a fast multiplier," *IEEE Transactions on Electronic Computers*, Vol. EC-13, pp. 14–17, 1964.  
[2] R. S. Waters, E. E. Swartzlander, "A reduced complexity Wallace multiplier reduction," *IEEE Transactions on Computers*, 2010.  
[3] S. Asif, Y. Kong, "Low Area Wallace Multiplier," *VLSI Design*, Vol. 2014.  
[4] M. J. Rao, S. Dubey, "A high speed and area efficient Booth recoded Wallace tree multiplier for Fast Arithmetic Circuits," *IEEE PrimeAsia*, Hyderabad, India, Dec. 2012, pp. 220–223.  
[5] Karthick, S. Karthika, S. Valannathy, "Design and Analysis of Low Power Compressors," *IJAREEIE*, Issue 6, Dec. 2012.  
[6] S. T. Oskuii, P. G. Kjeldsberg, "Power optimized partial product reduction interconnect ordering in parallel multipliers," *NORCHIP*, Aalborg, Nov. 2007, pp. 1–6.  
[7] M. V. P. Kumar, S. Sivanantham, S. Balamurugan, P. S. Mallick, "Low power reconfigurable multiplier with reordering of partial products," *IEEE ICSCCN*, July 2011, pp. 532–536.  
[8] P. Anitha, P. Ramanathan, "A new hybrid multiplier using Dadda and Wallace method," *IEEE ICECS*, Coimbatore, India, Feb. 2014, pp. 1–4.  
[9] S. Murugeswari, S. K. Mohideen, "Design of area efficient and low power multipliers using multiplexer based full adder," *IEEE ICCTET*, Enathi, India, July 2014, pp. 388–392.  
[10] K. A. C. Bickerstaff, M. Schulte, E. E. Swartzlander, "Reduced area multipliers," *IEEE ASAP*, Venice, Oct. 1993, pp. 478–489.  
[11] K. Ramesh et al., "Design of High-Speed Wallace Tree Multiplier Used Full-Adder," *IEEE International BIT Conference (BITCON-24)*, 2024 (DOI: `10.1109/BITCON63716.2024.10985663`).
