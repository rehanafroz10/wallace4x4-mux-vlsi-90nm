# Phase 1: Design Specification (`wallace4x4_mux`)

## 1. Project & Base Paper Reference
- **Project Title:** Design and Implementation of High Speed 4x4 Wallace Tree Multiplier Using Multiplexer-Based Full Adder in 90nm CMOS (GPDK090)
- **Prefix:** `wallace4x4_mux`
- **Base Paper:** K. Ramesh et al., *"Design of High-Speed Wallace Tree Multiplier Used Full-Adder"*, 2024 IEEE International BIT Conference (BITCON-24), DOI: `10.1109/BITCON63716.2024.10985663` (`~/1234.pdf`).
- **Paper Claims Summary:**
  - Replaces the second XOR gate and carry majority network in a conventional Full Adder with two 2:1 multiplexers driven by `x = B ^ C` (Fig. 2 of `1234.pdf`).
  - Claims critical path delay `Delay = XORΔ + MUXΔ`.
  - Reports Synopsys Design Compiler (SAED90nm CMOS) synthesis reductions for 8-bit (power −29.94%, area −45.38%, delay −11.8%) and 16-bit (power −44.97%, area −46.13%, delay −29.45%), averaging −37.45% power, −45.75% area, −17.65% delay. (Note: Table I is referenced in text of `1234.pdf` but not printed; Fig. 1 shows a 4-bit schematic `fa1..fa7`).
  - In this project, all designs are implemented for **4×4** on **Cadence GPDK090 / GSCLIB090** and evaluated using **actual measured tool outputs only**.

---

## 2. Full Adder Variants & Formal Proof

### 2.1 Design 1 (Baseline): Conventional Full Adder (`fa_conv`)
- **Boolean Equations:**
  - `Sum = A ^ B ^ C`
  - `Carry = (A & B) | (B & C) | (C & A) = (A & B) | (C & (A ^ B))`
- **Gate Structure:** 2× `xor2` + 2× `and2` + 1× `or2` (static CMOS gate-level).
- **Critical Path:** `2 × XORΔ` (for `Sum`) or `XORΔ + ANDΔ + ORΔ` (for `Carry`).

### 2.2 Design 2 (Proposed, Paper Fig. 2): Static CMOS MUX-Based Full Adder (`fa_mux`)
- **Boolean Equations:**
  - `x = B ^ C`
  - `Sum = x ? ~A : A`
  - `Carry = x ? A : B`
- **Boolean Algebra Proof:**
  1. **Sum Proof:**
     ```
     Sum = (B ^ C) ? ~A : A
         = (~(B ^ C) & A) | ((B ^ C) & ~A)
         = (B ^ C) ^ A
         = A ^ B ^ C
     ```
     Expands identically to minterms `m1, m2, m4, m7`: `~A~BC + ~AB~C + A~B~C + ABC`.
  2. **Carry Proof:**
     ```
     Carry = (B ^ C) ? A : B
           = ((B ^ C) & A) | (~(B ^ C) & B)
           = (B~C + ~BC)A + (BC + ~B~C)B
           = AB~C + A~BC + BC
           = AB~C + A~BC + BC(A + ~A)
           = AB~C + A~BC + ABC + ~ABC
           = AB(C + ~C) + BC(A + ~A) + AC(B + ~B)
           = AB + BC + CA
     ```
     Q.E.D.
- **Gate Structure:** 1× `xor2` + 1× `inv` + 2× `mux2_cmos` (static CMOS 2:1 MUX).
- **Critical Path:** `XORΔ + MUXΔ` (both `Sum` and `Carry` depend in parallel on `x = B ^ C`, eliminating the second XOR stage).

### 2.3 Design 3 (Novelty): Transmission-Gate MUX/XOR Full Adder (`fa_tg`)
- **Architecture:** Implements the exact same `x = B ^ C`, `Sum = x ? ~A : A`, `Carry = x ? A : B` equations using complementary **Transmission-Gate (TG)** logic (`mux2_tg` + TG-based `xor2_tg`) with shared input inverters:
  - `Ab = ~A` (2T), `Bb = ~B` (2T), `Cb = ~C` (2T)
  - `x = (B & ~C) | (~B & C)` using 2 TGs (4T) + `xb = ~x` (2T)
  - `Sum` TG-MUX (`x ? Ab : A`): 2 TGs (4T)
  - `Carry` TG-MUX (`x ? A : B`): 2 TGs (4T)
  - **Total Transistor Count:** **20T** full-swing CMOS (vs 46T static-CMOS gate `fa_conv` and 34T static-CMOS `fa_mux` with AOI/OAI MUXes).

### 2.4 Exhaustive Truth-Table Verification (Verified via `scripts/phase1_verify_math.py`)

| `A` | `B` | `C` | `x = B^C` | `Sum_conv` | `Carry_conv` | `Sum_mux` | `Carry_mux` | Match |
| :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | OK |
| 0 | 0 | 1 | 1 | 1 | 0 | 1 | 0 | OK |
| 0 | 1 | 0 | 1 | 1 | 0 | 1 | 0 | OK |
| 0 | 1 | 1 | 0 | 0 | 1 | 0 | 1 | OK |
| 1 | 0 | 0 | 0 | 1 | 0 | 1 | 0 | OK |
| 1 | 0 | 1 | 1 | 0 | 1 | 0 | 1 | OK |
| 1 | 1 | 0 | 1 | 0 | 1 | 0 | 1 | OK |
| 1 | 1 | 1 | 0 | 1 | 1 | 1 | 1 | OK |

---

## 3. 4×4 Wallace Tree Multiplier Architecture

- **Operands:** `A[3:0]`, `B[3:0]` → **Product:** `P[7:0]`
- **Partial Products:** 16 AND gates (`pp[i][j] = A[j] & B[i]`, weight `k = i + j`)
- **Initial Column Heights (Col 6 → Col 0):** `1, 2, 3, 4, 3, 2, 1`

### Stage-Wise Reduction Schedule
| Stage | Bit 6 | Bit 5 | Bit 4 | Bit 3 | Bit 2 | Bit 1 | Bit 0 | Resources |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | --- |
| **Input PPs** | `p33` (1) | `p23,p32` (2) | `p13,p22,p31` (3) | `p03,p12,p21,p30` (4) | `p02,p11,p20` (3) | `p01,p10` (2) | `p00` (1) | 16 AND2 |
| **Stage 1** | pass `p33` | pass `p23,p32` | **FA3**(`p13,p22,p31`) | **FA2**(`p03,p12,p21`) + `p30` | **FA1**(`p02,p11,p20`) | **HA1**(`p01,p10`) | `P[0]=p00` | **1 HA + 3 FA** |
| **Stage 2 Inputs** | `p33` (1) | `p23,p32,c_fa3` (3) | `s_fa3,c_fa2` (2) | `s_fa2,p30,c_fa1` (3) | `s_fa1,c_ha1` (2) | `P[1]=s_ha1` (1) | `P[0]` (1) | — |
| **Stage 2** | pass `p33` | **FA5**(`p23,p32,c_fa3`) | **HA3**(`s_fa3,c_fa2`) | **FA4**(`s_fa2,p30,c_fa1`) | **HA2**(`s_fa1,c_ha1`) | `P[1]` | `P[0]` | **2 HA + 2 FA** |
| **Stage 3 (4-bit CPA)** | **FA8**(`p33,c_fa5,c5`) | **FA7**(`s_fa5,c_ha3,c4`) | **FA6**(`s_ha3,c_fa4,c3`) | **HA4**(`s_fa4,c_ha2`) | `P[2]=s_ha2` | `P[1]` | `P[0]` | **1 HA + 3 FA** |
| **Outputs** | `P[7], P[6]` | `P[5]` | `P[4]` | `P[3]` | `P[2]` | `P[1]` | `P[0]` | **Total: 4 HA + 8 FA** |

### Wallace vs. Dadda 4×4 Comparison (Verified 256/256 PASS)
- **Wallace 4×4:** Stage 1 (`1 HA + 3 FA`), Stage 2 (`2 HA + 2 FA`), Stage 3 (`1 HA + 3 FA`, 4-bit CPA) → **4 HA + 8 FA**.
- **Dadda 4×4:** Stage 1 (`2 HA`, height ≤ 3), Stage 2 (`4 FA`, height ≤ 2), Stage 3 (`2 HA + 4 FA`, 6-bit CPA) → **4 HA + 8 FA** (lighter Stage 1, wider 6-bit final CPA).
- Dot-diagram saved at `report/fig1_wallace_dot_diagram.png` and `report/fig1_wallace_dot_diagram.svg`.
