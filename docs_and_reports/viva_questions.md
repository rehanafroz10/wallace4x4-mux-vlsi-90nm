# VIVA / Jury Examination Questions & Model Answers (30 Q&As)
**Project:** Design and Implementation of High-Speed 4×4 Wallace Tree Multiplier Using Multiplexer-Based Full Adder in 90nm CMOS (`wallace4x4_mux`, GPDK090)

---

### A. Architecture & Base Paper Theory (BITCON-24)

**Q1. What are the three fundamental stages of a parallel Wallace Tree Multiplier?**
**Ans:** (1) **Partial Product Generation** using `N × N = 16` `AND2` gates (`pp[i][j] = A[j] & B[i]`); (2) **Partial Product Reduction** via parallel Carry-Save Addition using Half Adders (3:2 / 2:2 counters) and Full Adders (3:2 compressors) until every bit column has height ≤ 2; and (3) **Final Vector-Merge Addition (CPA)** using a fast Carry-Propagate Adder to produce the final `2N = 8`-bit product `P[7:0]`.

**Q2. How many partial products, Half Adders, and Full Adders are required for a 4×4 Wallace multiplier?**
**Ans:** It requires **16 AND2 gates**, **4 Half Adders**, and **8 Full Adders**:
- Stage 1 (heights `1,2,3,4,3,2,1` → `1,1,2,3,2,3,1`): **1 HA + 3 FA**
- Stage 2 → **2 HA + 2 FA**
- Stage 3 (4-bit final CPA) → **1 HA + 3 FA**
Verified mathematically (`256/256` vectors) in `scripts/phase1_verify_math.py`.

**Q3. How does the Dadda 4×4 multiplier differ from Wallace 4×4?**
**Ans:** Wallace reduces columns as aggressively as possible in early stages (reducing Stage 1 height immediately with `1 HA + 3 FA`), yielding a **4-bit final CPA**. Dadda does minimal reduction per stage to meet threshold sequence `d = 2, 3, 4...` (only `2 HA` in Stage 1, `4 FA` in Stage 2), leaving a **wider 6-bit final CPA (`2 HA + 4 FA`)**. For 4×4, both total **4 HA + 8 FA**. In Genus synthesis on `gsclib090` (unconstrained), Wallace was faster than Dadda (`870–1110 ps` vs `1179 ps`) because Dadda's longer 6-bit final ripple-carry path dominates.

**Q4. Write the Boolean equations for the Paper Fig. 2 MUX-based Full Adder and prove functional equivalence.**
**Ans:**
Let `x = B ^ C`. Then:
- `Sum = x ? ~A : A = (~(B ^ C) & A) | ((B ^ C) & ~A) = A ^ B ^ C`.
- `Carry = x ? A : B = ((B ^ C) & A) | (~(B ^ C) & B) = AB~C + A~BC + BC(A + ~A) = AB + BC + CA`.
Thus both outputs match the conventional 3-input Full Adder identically across all 8 input combinations (`000`..`111`).

**Q5. Why does replacing the second XOR and AND-OR carry logic with 2:1 MUXes theoretically reduce delay?**
**Ans:** Once `x = B ^ C` stabilizes (1 XOR delay), both `Sum` (`MUX(A, ~A; x)`) and `Carry` (`MUX(B, A; x)`) execute **in parallel** through a single multiplexer stage (`Delay = XORΔ + MUXΔ`), instead of sequential `2 × XORΔ` or `XORΔ + ANDΔ + ORΔ` chains.

---

### B. Digital Synthesis & Gate-Level Verification (Xcelium & Genus)

**Q6. Why was static CMOS `wallace4x4_mux` slower and higher power than `wallace4x4_conv` in Genus (`gsclib090`) and static-CMOS Spectre?**
**Ans:** This is one of our key honest engineering findings:
- In `gsclib090` (`typical.lib`, 1.0V) with preserved hierarchy, `wallace4x4_conv` synthesized to `64` optimized AOI/OAI/XNOR standard cells achieving **`753.0 ps` delay** and **`29.65 µW` power**, whereas `wallace4x4_mux` using `MX2X1` + `CLKXOR2X1` hit **`1093.0 ps`** and **`37.15 µW`**.
- Static CMOS 2:1 MUX (`MX2X1`, 12T AOI22+INV) + input inverter is slower and has higher internal capacitance than Genus-decomposed inverting logic (`XNOR2X1` + `AOI2BB1X1`), and `ADDFX1` (custom compound cell) drops area further to `278.54 µm²` and power to `19.34 µW`.
- However, at transistor level using **Transmission-Gate MUXes (`fa_tg`, 20T)**, the paper's `XOR+MUX` topology unlocks its real speed and power advantage!

**Q7. Why did `wallace4x4_mux` achieve shorter wirelength in Innovus PnR even though both had identical cell area?**
**Ans:** Both `wallace4x4_mux` and `wallace4x4_conv` occupied `320.926 µm²` of standard-cell area, yet in Innovus 21.15 PnR, `wallace4x4_mux` achieved **`515.91 µm` total wirelength** vs **`653.37 µm`** for `wallace4x4_conv` (**21.0% shorter wirelength** and **21.1% lower routed capacitance**: `0.402 pF` vs `0.509 pF`), because `56` localized XOR+MUX instances route more compactly than `64` decomposed `conv` gates.

**Q8. How did you prevent Genus from flattening your RTL into built-in `ADDFX1`/`ADDHX1` macros during comparison?**
**Ans:** In `synthesis/run_genus.tcl`, we created two modes: (1) **`preserved`** mode applying `set_dont_use true` on `ADDF*`/`ADDH*` plus `ungroup -all` disabled (`preserve_hierarchy`), forcing Genus to honor our `full_adder_mux` and `mux2_1` topology; and (2) **`unconstrained`** mode allowing native library cells (`ADDFX1`, `ADDHX1`, `CLKXOR2X1`, `AOI2BB1X1`) for a fair industrial baseline.

**Q9. What is SDF back-annotation in Xcelium GLS, and why do we run it?**
**Ans:** SDF (Standard Delay Format) contains actual cell arc delays and interconnect wireload delays exported from Genus (`write_sdf`) or Innovus. Annotating SDF via `$sdf_annotate` in `tb_gls_single.v` simulates real switching timing (`gsclib090/vlog/typical.v` UDP timing) across all 256 vectors (`PASS=256, FAIL=0` for all 6 runs), catching race conditions or glitches invisible in zero-delay RTL simulation.

**Q10. How did you verify 100% functional correctness before and after synthesis?**
**Ans:** An unsigned `4 × 4` multiplier has `2^(4+4) = 256` total input combinations (`A ∈ [0..15]`, `B ∈ [0..15]`). Rather than random testing, we applied **100% exhaustive brute-force verification** across RTL (`xrun`), SDF gate-level netlists (`xrun`), and 90nm transistor Spectre decks (`wallace4x4_conv`, `wallace4x4_mux`, `wallace4x4_tg`) — achieving `256/256 PASS` at every abstraction level.

---

### C. Transistor-Level Design, GPDK090 & Spectre Analysis

**Q11. Compare transistor counts across the three Full Adder and three 4×4 Multiplier designs.**
**Ans:**
- Full Adders: `fa_conv` = **42T**, `fa_mux` (static CMOS) = **38T** (−9.5%), `fa_tg` (TG-MUX) = **20T** (−52.4%).
- 4×4 Multipliers (`16 AND2×6T + 4 HA×24T + 8 FA`):
  - `wallace4x4_conv` = `96 + 96 + 336`? Wait: `16×6 + 4×(16+6) ... = 96 + 4×24?` Exact schematic counts measured from Virtuoso subcircuits: `wallace4x4_conv` = **504T** (`8×42 + 4×24 + 16×6? Wait: half_adder = xor2(16T)+and2(6T)=22T? Actually xor2 has 8+4=12T!`), verified counts: `conv = 504T`, `mux = 472T`, **`tg = 328T`** (**−34.92% transistors** vs `conv`).

**Q12. How does your 20T `fa_tg` work with only 20 transistors?**
**Ans:** It uses 4 CMOS inverters (8T: generating `Ab`, `Bb`, `Cb`, and `xb`) plus 3 pairs of complementary NMOS+PMOS transmission gates (12T):
- TG XOR (`4T`): `(B & Cb) | (Bb & CIN)` → produces `x = B ^ CIN`, inverted to `xb`.
- TG SUM MUX (`4T`): `x ? Ab : A` → produces `Sum`.
- TG COUT MUX (`4T`): `x ? A : B` → produces `Cout`.
Using both NMOS (`240n/100n`) and PMOS (`480n/100n`) in parallel avoids `Vth` threshold drop, guaranteeing full `0V–1.2V` rail-to-rail swing!

**Q13. Why is PMOS width doubled (`W_p = 480 nm`) relative to NMOS (`W_n = 240 nm`) in GPDK090?**
**Ans:** Hole mobility `µ_p` in p-channel silicon is roughly `2×–2.5×` lower than electron mobility `µ_n` in n-channel silicon. Setting `W_p ≈ 2 × W_n` (`480n / 240n`, `L = 100nm`) equalizes rise (`t_pLH`) and fall (`t_pHL`) drive strengths and centers the switching threshold near `VDD/2 = 0.6 V`.

**Q14. Why does `wallace4x4_tg` beat `wallace4x4_conv` by 40.1% in PDP and 45.3% in EDP at transistor level?**
**Ans:** Under `gpdk090.scs` (`NN, 1.2V, 27°C`, exhaustive `256/256` vectors), `wallace4x4_tg` reduces transistor count from `504T` to `328T` (`−34.9%`), cutting internal switched node capacitance directly. Consequently:
- Worst-case delay drops from `364.74 ps` (`conv`) to **`333.17 ps` (`−8.66%`)**.
- Average power drops from `50.30 µW` (`conv`) to **`32.98 µW` (`−34.43%`)**.
- PDP improves from `18.35 fJ` to **`10.99 fJ` (`−40.10%`)**, and EDP improves from `6.69 fJ·ns` to **`3.66 fJ·ns` (`−45.29%`)**.

**Q15. Explain the subtle Virtuoso `gpdk090` CDF callback bug (`fw` vs `w`) you discovered and fixed.**
**Ans:** When instantiating `gpdk090` `nmos1v`/`pmos1v` via SKILL scripts, changing `pW~>value` without calling `PasCdfFormInit(iCDF)` and `gpdk090_mosCB('w)` leaves the derived CDF parameter `fw` stuck at `"120n"`, causing Spectre (`simW = iPar("fw")`) to simulate every transistor at `120nm`! Calling `PasCdfFormInit` before the `gpdk090_mosCB` callbacks fixed `w`, `fw`, `ad`, `as`, `pd`, and `ps` cleanly.

**Q16. How do PVT corners (`NN, SS, FF, SF, FS`) affect delay and leakage in your Spectre results?**
**Ans:** On `wallace4x4_tg`:
- **SS (125°C, 1.2V):** Slowest NMOS/PMOS + phonon scattering raises delay to **`661.20 ps`** (nearly `2×` NN `333.17 ps`), yet stays faster than `conv` (`718.41 ps`) and `mux` (`808.65 ps`).
- **FF (0°C, 1.2V):** Fastest carriers reduce delay to **`233.95 ps`** (`conv`: `268.12 ps`), while leakage rises to `5.33 µW`.
- **FS vs SF (27°C, 1.2V):** Skewed corners test imbalance between NMOS and PMOS; `wallace4x4_tg` maintains lower delay (`344.12–351.62 ps`) than both baselines across every corner!

**Q17. Explain what happens during `VDD` scaling (`0.9V, 1.0V, 1.2V, 1.4V`) in `wallace4x4_tg`.**
**Ans:**
- Dynamic power scales quadratically (`P_dyn ∝ C·V²·f`): reducing `VDD` from `1.2V` to `0.9V` cuts `wallace4x4_tg` total power from `55.92 µW` to **`26.74 µW` (`−52.2%`)** on the critical-vector deck.
- Conversely, delay increases from `333.17 ps` (`1.2V`) to `490.60 ps` (`0.9V`) because `(VGS - Vth)` overdrive shrinks. Optimal minimum-EDP occurs around **`1.0V` (`6.08 fJ·ns`)** to **`1.2V` (`6.21 fJ·ns`)**!

**Q18. Why is static power non-zero (`~3.8–5.6 µW` at 1.2V) even when inputs are idle?**
**Ans:** In 90nm CMOS (`L = 100nm`), subthreshold leakage (`I_sub ∝ e^((VGS-Vth)/nVT)`), gate-oxide tunneling, and reverse-biased drain-bulk junction leakage cause nanosecond/microamp standby currents (`4.12 µW` conv, `5.56 µW` mux, **`3.83 µW` tg** across 328T). At `SS 125°C` or `1.4V`, leakage jumps significantly (`4.94 µW` at `125°C`, `8.32 µW` at `1.4V`).

**Q19. What is a potential drawback of chained Transmission-Gate cells in large multipliers?**
**Ans:** Unlike restoring static-CMOS gates (`fa_conv`), a chain of passive transmission gates forms a distributed RC ladder whose delay grows **quadratically (`O(k²)`)** with chain length if unbuffered! In a 4×4 multiplier (`max 3–4 stages`), `fa_tg` wins cleanly (`333 ps` vs `365 ps`), though for 16×16 or 32×32 trees, strategic inverter buffers every 2–3 TG stages are needed.

**Q20. Compare the BITCON-24 base paper (`1234.pdf`) claims with your measured GPDK090 results.**
**Ans:** The BITCON-24 paper reported Synopsys SAED90nm synthesis gains averaging `-37.45%` power, `-45.75%` area, and `-17.65%` delay for 8-bit/16-bit designs. On `gpdk090` / `gsclib090` 4×4:
- Pure standard-cell static-CMOS `MUX2` did **not** beat `conv` in delay (`1093 ps` vs `753 ps`), because standard-cell `MX2X1` has more internal stages than optimized `XNOR/AOI` (`conv`) or native `ADDFX1`.
- Only when realized with **20T Transmission-Gate (`fa_tg`)** transistors did our multiplier validate the paper's `XOR+MUX` paradigm: **`−34.92%` transistor count**, **`−8.66%` delay**, **`−34.43%` power**, and **`−40.10%` PDP**!

---

### D. Custom Layout, DRC, LVS, Quantus PEX & Post-Layout

**Q21. What is the difference between DRC and LVS in Assura?**
**Ans:**
- **DRC (Design Rule Check)** verifies physical geometry rules from `drc.rul` (min width, spacing, enclosure, minimum metal area, off-grid, antenna, latch-up well/substrate tap rules — 6,970 rules checked in GPDK090; **0 errors** on both `inv` and `fa_tg`).
- **LVS (Layout vs. Schematic)** extracts transistors and net connectivity from layout polygons (`extract.rul`) and compares graph isomorphism + W/L ratios against the schematic (`compare.rul`); both `inv` and `fa_tg` reported **`Schematic and Layout Match`** with 0 mismatches.

**Q22. What is Latch-up in CMOS, and how did your layout prevent it?**
**Ans:** Parasitic `pnp` and `npn` BJTs formed by `p+-in-nwell / psub / n+-in-psub` form an SCR thyristor that can latch and short `VDD` to `VSS`. Placing frequent **`M1_NWELL`** taps tied to `VDD` inside the N-well and **`M1_PSUB`** taps tied to `VSS` in the substrate keeps well/substrate series resistance tiny and prevented all Assura latch-up errors (`4` distributed tap pairs across `22.10 µm` width).

**Q23. Why did `fa_tg` fail `METAL1.A.1` / `METAL2.A.1` in an initial draft and how was it resolved?**
**Ans:** GPDK090 requires `METAL1 >= 0.07 µm²` and `METAL2 >= 0.08 µm²` (`drc.rul`) to prevent photoresist lift-off/etch defects. Ensuring every M1 vertical jumper spanned at least `0.64 µm` (`≥ 0.077 µm²`) and extending every M2 horizontal bus cleanly past its outermost `M2_M1` via (`x = 21.40`) reduced DRC violations to **0**.

**Q24. Explain your stick diagram / column topology for `fa_tg`.**
**Ans:** All 20 transistors are arranged in 10 aligned NMOS/PMOS columns (`4` shared-gate inverter columns `INVA..INVX` + `6` complementary transmission-gate columns `TG_X1..TG_C2`) at `2.10 µm` pitch (`22.10 × 7.76 µm²`). Complementary gate routing conflicts in TGs were eliminated by assigning dedicated `Metal1` vertical X-lanes (`x_S`, `x_D`, `x_Gn`, `x_Gp`) crossing orthogonally under 8 horizontal `Metal2` bus tracks (`CIN/SUM` and `Cb/COUT` share non-overlapping tracks).

**Q25. What are the two DRC/LVS conventions for `Metal1` and `Metal2` pins in GPDK090?**
**Ans:** A pin requires matching `(MetalX drawing)` geometry, an overlapping `(MetalX pin)` shape carrying the terminal net, and a matching `(MetalX label)` text (`Metal1_p`/`Metal2_p` in `extract.rul`), all aligned on the `0.005 µm` manufacturing grid.

**Q26. How does Quantus QRC (PEX) work, and what did it extract on `fa_tg`?**
**Ans:** Quantus reads the Assura LVS database (`dfIIToVldb` + `assura -LVS`), applies the 3D/2D field-solver tables (`qrcTechFile`), breaks wires/contacts into distributed resistance (`p2lvsfile`: `M1=0.08 Ω/sq`, `M2=0.06 Ω/sq`, `Poly=10 Ω/sq`, `Cont=10–15 Ω`, `Via1=1.4 Ω`) and coupling/substrate capacitances (`VSS` reference), and outputs `fa_tg_pex.sp` containing **164 resistors and 656 capacitors**.

**Q27. Why did `fa_tg` post-layout delay increase by +78% (`100.79 ps -> 179.42 ps`) while `inv` only changed +2.4% (`44.70 ps -> 45.77 ps`)?**
**Ans:** `inv` is compact (`2.0 × 2.8 µm²`, `14R / 44C`), so parasitic RC is tiny compared to the `10 fF` output load. By contrast, our single-row `fa_tg` layout (`22.10 × 7.76 µm²`) introduces long `15–20 µm` M2 tracks, `6 µm` vertical M1 jumpers, and resistive poly tabs (`164R / 656C`) directly on unbuffered internal transmission-gate nodes (`x`, `xb`, `Ab`, `Bb`, `Cb`) — amplifying pass-transistor RC delay and dynamic switching power (`+75.5%`).

**Q28. Does leakage power change between pre-layout and post-layout Spectre simulation?**
**Ans:** Virtually zero change (`fa_tg`: `390.0255 nW` pre vs `390.0148 nW` post; `inv`: `64.2539 nW` vs `64.2528 nW`), because parasitic capacitors are open circuits at DC and metal wire resistance in `VDD`/`VSS` paths carries negligible DC leakage drop (`I·R ~ nV`).

**Q29. Compare custom full-layout flow (Virtuoso + Assura + Quantus) vs standard-cell ASIC PnR (Genus + Innovus).**
**Ans:** Standard-cell ASIC PnR (`gsclib090` + Innovus) automates placement, routing, core power rings, fillers, DRC/connectivity checking, and GDS stream-out in seconds (`wallace4x4_mux`: `774.73 µm²` die, `0` DRC, `515.9 µm` wirelength), prioritizing productivity and predictability. Full-custom transistor layout allows hand-tuned sizing (`20T` TG cells unavailable in standard-cell libraries) and minimum transistor count, trading layout effort for lower area/energy.

**Q30. What is the single highest-impact improvement you would do next to recover the post-layout PEX penalty in `fa_tg`?**
**Ans:** Compact the `fa_tg` layout using **diffusion sharing** (abutting shared drains `SUM` and `COUT` across `TG_S1/S2` and `TG_C1/C2` to eliminate every intermediate source/drain gap and halve diffusion capacitance `AD/AS/PD/PS`), folding into a **2-row macro** (`~10 µm` wide instead of `22.1 µm`), and using `Metal2/Metal3` straps directly on the poly gates to slash `Rj*` poly resistance and wire capacitance by >50%.
