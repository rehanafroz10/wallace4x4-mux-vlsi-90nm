# High-Speed 4×4 Wallace Tree Multiplier Using Multiplexer-Based Full Adder in 90nm CMOS

[![Flow](https://img.shields.io/badge/VLSI%20Flow-Hybrid%20(ASIC%20%2B%20Full--Custom)-1B365D.svg)](#design-methodology-semi-custom--full-custom)
[![Technology](https://img.shields.io/badge/PDK-Cadence%20GPDK090%20%2F%20GSCLIB090%20(90nm)-0F766E.svg)](#)
[![Signoff](https://img.shields.io/badge/Assura%20GDS%20DRC%2FLVS-0%20Errors%20%2F%20Match-16A34A.svg)](#5-custom-layout-assura-gds-verification--quantus-pex)
[![Verification](https://img.shields.io/badge/8x8%20IP%20Scaling-65%2C536%2F65%2C536%20PASS-2563EB.svg)](#6-reusable-4x4-ip-library--verified-8x8-scaling)

A complete **RTL-to-GDSII** and **Transistor-Level Full-Custom** VLSI implementation and benchmarking study of a **4×4 Wallace Tree Multiplier** using Multiplexer-based Full Adders in **90nm CMOS** (inspired by **IEEE BITCON-24**, K. Ramesh et al., DOI: [`10.1109/BITCON63716.2024.10985663`](https://doi.org/10.1109/BITCON63716.2024.10985663)), executed 100% on real Cadence EDA tools (**Xcelium 22.09**, **Genus 21.14**, **Innovus 21.15**, **Virtuoso**, **Spectre 21.1**, **Assura**, **Quantus PEX**) with **zero synthetic or fabricated metrics**.

---

## Key Highlights & Engineering Findings

- **Hybrid Dual-Flow Implementation:** Evaluates the XOR+MUX Full Adder topology across **both** Semi-Custom Standard-Cell ASIC synthesis/PnR (`gsclib090`) and Full-Custom Transistor + Layout design (`gpdk090`).
- **Architectural Insight (Static CMOS vs. Transmission Gate):** Standard-cell static CMOS 2:1 MUX (`MX2X1` = AOI22+INV) does **not** beat Genus-decomposed `XNOR+AOI` gates (`1093 ps` vs. `753 ps`), **yet** in Innovus PnR its regular structure cuts matched-footprint wirelength by **21.0%** (`515.91 µm` vs. `653.37 µm`). Realizing the architecture at transistor level using a **custom 20T Transmission-Gate MUX Full Adder (`fa_tg` / `wallace4x4_tg`)** delivers **−34.92% transistors (328T vs. 504T)**, **−8.66% delay (`333.17 ps`)**, **−34.43% average power (`32.98 µW`)**, **−40.10% PDP (`10.99 fJ`)**, and **−45.29% EDP (`3.66 fJ·ns`)** across `256/256` exhaustive Spectre vectors and all **8 PVT/VDD corners**.
- **Direct GDSII Tapeout Signoff:** Verified binary **GDS2** streams directly with Cadence **Assura DRC (0 errors)** and **Assura LVS (`Schematic and Layout Match`)** for `inv.gds`, `fa_tg.gds`, and the Innovus-merged `wallace4x4_mux_signoff.gds` (`56/56` stdcells, `66/66` nets, `18/18` pins including `Metal5` `VDD`/`VSS`).
- **Reusable 4×4 IP Library & Verified 8×8 Scaling:** Built standalone `wallace4x4_ip_lib` (17 clean schematic/symbol cells + `.lef`/`.lib`/signoff GDS layout) and instantiated **`4 × wallace4x4_mux` + `15 × fa_mux` + `4 × half_adder`** into `wallace8x8_hier` — verified with **`schCheck (0 errors, 0 warnings)`** and **`65,536 / 65,536 PASS`** exhaustive Xcelium simulation.

---

## Repository Structure

| Folder | Contents | README |
|---|---|---|
| `01_rtl_and_testbench/` | Structural Verilog RTL (`wallace4x4_conv`, `wallace4x4_mux`, `wallace4x4_dadda`), testbenches, Xcelium logs | [View](01_rtl_and_testbench/README.md) |
| `02_genus_synthesis/` | Genus 21.14 Tcl scripts, SDC constraints, mapped gate-level netlists, timing/area/power/gate reports | [View](02_genus_synthesis/README.md) |
| `03_innovus_pnr/` | Innovus 21.15 PnR & signoff IP export Tcl scripts, MMMC config, DRC/connectivity/timing/power reports | [View](03_innovus_pnr/README.md) |
| `04_virtuoso_and_spectre/` | SKILL generator (`18` schematics, `16` symbols), automated Spectre sweep runner, FA/4×4/PVT CSVs | [View](04_virtuoso_and_spectre/README.md) |
| `05_layout_assura_pex/` | Custom `inv` & `fa_tg` SKILL layouts, Assura DRC/LVS & direct GDS2 scripts, Quantus PEX results, custom GDS | [View](05_layout_assura_pex/README.md) |
| `06_ip_library_and_8x8_scaling/` | Standalone 4×4 IP library builder SKILL, `.lef`/`.lib` macro views, `wallace8x8_hier` RTL/TB & 65,536-vector log | [View](06_ip_library_and_8x8_scaling/README.md) |
| `docs_and_reports/` | Design specification, full technical report (`.md`/`.docx`), 21-slide PPTX, 30 Viva Q&As | — |
| `images/` | Organized high-resolution screenshots & charts for every single flow stage | Below |
| `GITHUB_PUSH_GUIDE.md` | Step-by-step instructions to push this repository to GitHub | [View](GITHUB_PUSH_GUIDE.md) |

---

## Design Methodology (Semi-Custom + Full-Custom)

| Methodology | Cadence Tools & PDK | Artifacts Built | Key Purpose |
|---|---|---|---|
| **Semi-Custom (ASIC Flow)** | Xcelium 22.09, Genus 21.14, Innovus 21.15 (`gsclib090`) | Synthesized netlists, Floorplan, Power Grid, Routed Chip Die, `.gds/.lef/.lib` | Verify BITCON-24 claims on industrial standard cells & quantify PnR wirelength/timing |
| **Full-Custom (Transistor + Layout)** | Virtuoso, Spectre 21.1, Assura, Quantus (`gpdk090`) | 18 schematics (`fa_conv` 42T, `fa_mux` 38T, `fa_tg` 20T), custom cell layouts, PEX RC extraction | Unlock real XOR+MUX speed/power gains via 20T Transmission Gates & layout signoff |

---

## Visual Walkthrough Across All Stages

### 1. Architecture & Topology Diagrams

Let $x = B \oplus C$. Then $\text{Sum} = x\ ?\ \overline{A} : A = A \oplus B \oplus C$ and $\text{Carry} = x\ ?\ A : B = AB + BC + CA$, making the critical path $T_{\text{XOR2}} + T_{\text{MUX2}}$. The 4×4 Wallace tree compresses 16 `AND2` partial products (`1, 2, 3, 4, 3, 2, 1` heights) in **3 stages** using **`4 Half Adders + 8 Full Adders`**.

| 4×4 Wallace Dot Diagram | 20T `fa_tg` Layout Stick Diagram | Floorplan & Macro Architecture |
| :---: | :---: | :---: |
| ![Dot Diagram](images/01_architecture_diagrams/01_wallace_dot_diagram.png) | ![Stick Diagram](images/01_architecture_diagrams/02_fa_tg_stick_diagram.png) | ![Floorplan Diagram](images/01_architecture_diagrams/03_wallace4x4_floorplan_diagram.png) |

---

### 2. RTL Verification & Cadence Genus 21.14 ASIC Synthesis (`gsclib090`)

Exhaustive Xcelium RTL simulation (`256/256 PASS`) and Genus 21.14 synthesis across both **`preserved`** (hierarchy intact) and **`unconstrained`** (`ADDFX1`/`ADDHX1` allowed) modes:

| Xcelium Exhaustive RTL Waveform (`256/256 PASS`) | Genus Delay, Power, PDP & Area Comparison |
| :---: | :---: |
| ![RTL Waveform](images/06_simulation_and_signoff/01_rtl_waveform.png) | ![Genus Comparison](images/02_genus_synthesis/01_genus_synthesis_comparison.png) |

![Genus Gate Breakdown](images/02_genus_synthesis/02_genus_gate_breakdown.png)

| Design & Mode | Gates | Area (µm²) | Delay (ps) | Total Power (µW) | PDP (fJ) | SDF GLS (`xrun`) |
|---|---:|---:|---:|---:|---:|---|
| `wallace4x4_conv` (`preserved`) | 64 | 320.926 | **753.0** | **29.65** | **22.32** | 256/256 PASS |
| `wallace4x4_mux` (`preserved`) | 56 | 320.926 | 1093.0 | 37.15 | 40.60 | 256/256 PASS |
| `wallace4x4_dadda` (`preserved`) | 56 | 320.926 | 1093.0 | 36.54 | 39.94 | 256/256 PASS |
| `wallace4x4_conv` (`unconstrained`) | 28 | 278.539 | 870.0 | 19.34 | 16.82 | 256/256 PASS |
| `wallace4x4_mux` (`unconstrained`) | 49 | 284.594 | 1110.0 | 27.87 | 30.94 | 256/256 PASS |
| `wallace4x4_dadda` (`unconstrained`) | 58 | 284.594 | 1179.0 | 30.69 | 36.19 | 256/256 PASS |

---

### 3. Cadence Innovus 21.15 Physical Design (Floorplan, Power Grid, Routed & Die View)

Signoff implementation of `wallace4x4_mux` (`890.114 µm²` die, `496.526 µm²` core, `56` logic cells + `FILL1/2/4/8`, `565.21 µm` wirelength, `+1.358 ns` OCV slack, `0 DRC / 0 Connectivity errors`):

| 01. Floorplan (8 Stdcell Rows) | 02. Power Grid (`M5/M4` Ring + Stripes) | 03. Placed Design |
| :---: | :---: | :---: |
| ![Floorplan](images/03_innovus_pnr/01_floorplan.png) | ![Power Grid](images/03_innovus_pnr/02_power_grid.png) | ![Placement](images/03_innovus_pnr/03_placement.png) |
| **04. Routed Signal Layout (M1–M6)** | **05. Final Signoff Chip Die View** | **06. Hierarchical Amoeba View** |
| ![Routed Layout](images/03_innovus_pnr/04_routed_layout.png) | ![Die View](images/03_innovus_pnr/05_die_view.png) | ![Amoeba View](images/03_innovus_pnr/06_amoeba_view.png) |

---

### 4. Virtuoso Wired Schematics & Spectre 21.1 Transistor Characterization (`GPDK090`, `1.2V`)

All `18` schematics inside `wallace4x4_lib` are fully Manhattan-wired and verified clean with **`schCheck (0 errors, 0 warnings)`**:

| `inv` (2T) | `mux2_cmos` (12T) | `mux2_tg` (4T TG Pair) |
| :---: | :---: | :---: |
| ![inv](images/04_virtuoso_schematics/01_sch_inv.png) | ![mux2_cmos](images/04_virtuoso_schematics/02_sch_mux2_cmos.png) | ![mux2_tg](images/04_virtuoso_schematics/03_sch_mux2_tg.png) |
| **`fa_conv` (42T Baseline)** | **`fa_mux` (38T Static CMOS)** | **`fa_tg` (20T TG-MUX Novelty)** |
| ![fa_conv](images/04_virtuoso_schematics/04_sch_fa_conv.png) | ![fa_mux](images/04_virtuoso_schematics/05_sch_fa_mux.png) | ![fa_tg](images/04_virtuoso_schematics/06_sch_fa_tg.png) |
| **`wallace4x4_conv` (504T)** | **`wallace4x4_mux` (472T)** | **`wallace4x4_tg` (328T Winner)** |
| ![wallace4x4_conv](images/04_virtuoso_schematics/07_sch_wallace4x4_conv.png) | ![wallace4x4_mux](images/04_virtuoso_schematics/08_sch_wallace4x4_mux.png) | ![wallace4x4_tg](images/04_virtuoso_schematics/09_sch_wallace4x4_tg.png) |

**Testbench (`tb_wallace4x4_mux`) & Spectre Measured Waveforms / Metrics:**

| Virtuoso Spectre Testbench | Standalone Full Adder (`1.2V, 10fF`) | 4×4 Multiplier Comparison (`256/256 PASS`) |
| :---: | :---: | :---: |
| ![TB](images/04_virtuoso_schematics/10_sch_tb_wallace4x4_mux.png) | ![FA Waveforms](images/06_simulation_and_signoff/02_spectre_fa_waveforms.png) | ![Mult Comparison](images/06_simulation_and_signoff/03_spectre_mult_comparison.png) |

| 4×4 Multiplier (`NN, 27°C, 1.2V`) | Transistors | Pass | Delay (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) | EDP (fJ·ns) |
|---|---:|---|---:|---:|---:|---:|---:|
| `wallace4x4_conv` | 504T | 256/256 | 364.74 | 50.30 | 4124.60 | 18.35 | 6.69 |
| `wallace4x4_mux` (Static CMOS) | 472T | 256/256 | 409.92 | 58.20 | 5556.04 | 23.86 | 9.78 |
| **`wallace4x4_tg` (20T TG-MUX)** | **328T (−34.9%)** | **256/256** | **333.17 (−8.7%)** | **32.98 (−34.4%)** | **3829.94** | **10.99 (−40.1%)** | **3.66 (−45.3%)** |

---

### 5. Custom Layout, Assura GDS Verification & Quantus PEX

| `inv` Layout (`2.0 × 2.8 µm²`) | `fa_tg` 20T Custom Layout (`22.10 × 7.76 µm²`) | Streamed `wallace4x4_mux_signoff.gds` Chip Layout |
| :---: | :---: | :---: |
| ![inv layout](images/05_virtuoso_layouts/01_lay_inv.png) | ![fa_tg layout](images/05_virtuoso_layouts/02_lay_fa_tg.png) | ![signoff GDS layout](images/05_virtuoso_layouts/03_lay_wallace4x4_mux_signoff_gds.png) |

| Quantus PEX Post-Layout Simulation (`fa_tg`: 164R, 656C) | Assura Direct GDSII Signoff & 8×8 Architecture Summary |
| :---: | :---: |
| ![PEX](images/06_simulation_and_signoff/04_postlayout_pex_waveform.png) | ![Assura and 8x8](images/06_simulation_and_signoff/05_assura_gds_and_8x8_summary.png) |

---

### 6. Reusable 4×4 IP Library & Verified 8×8 Scaling

Using the standalone **`wallace4x4_ip_lib`** and hard-macro deliverables (`.gds`, `.lef`, `.lib`), **`wallace8x8_hier`** was constructed from **`4 × wallace4x4_mux` + `15 × fa_mux` + `4 × half_adder`**, passing Virtuoso `schCheck (0 errors, 0 warnings)` and exhaustive Xcelium verification across all **`65,536 / 65,536`** 8-bit operand combinations (`FAIL = 0`).

![8x8 Schematic](images/04_virtuoso_schematics/11_sch_wallace8x8_hier.png)

---

## Documentation & Presentation Files

- **Full Technical Report (Markdown & Word):** [project_report.md](docs_and_reports/project_report.md) | [project_report.docx](docs_and_reports/project_report.docx)
- **21-Slide Presentation Deck:** [wallace4x4_mux_presentation.pptx](docs_and_reports/wallace4x4_mux_presentation.pptx)
- **Design Spec & 30 Viva Q&As:** [design_specification.md](docs_and_reports/design_specification.md) | [viva_questions.md](docs_and_reports/viva_questions.md)
- **GitHub Upload Instructions:** [GITHUB_PUSH_GUIDE.md](GITHUB_PUSH_GUIDE.md)
