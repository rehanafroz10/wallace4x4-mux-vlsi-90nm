#!/home/vlsi20/virtuoso-bridge-lite/.venv/bin/python3.9
"""
Phase 4: Automated Spectre Simulation & Measurement Suite for GPDK090.
Uses Virtuoso-exported `si` netlists and `/home/install/FOUNDRY/analog/90nm/models/spectre/gpdk090.scs`.

Outputs in ~/wallace4x4_project/results/:
  - spectre_fa_comparison.csv
  - spectre_mult_comparison.csv
  - spectre_corners_vdd.csv
  - spectre_summary.md
  - spectre_fa_waveforms.png
  - spectre_comparison_bars.png
"""

from __future__ import annotations

import argparse
import csv
import subprocess
from pathlib import Path
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

from virtuoso_bridge.spectre.psf import read_psf_ascii

PROJ = Path("/home/vlsi20/wallace4x4_project")
SPICE_DIR = PROJ / "spice"
RES_DIR = PROJ / "results"
MODELS_SCS = "/home/install/FOUNDRY/analog/90nm/models/spectre/gpdk090.scs"

FA_TCOUNT = {"fa_conv": 42, "fa_mux": 38, "fa_tg": 20}
MULT_TCOUNT = {
    "wallace4x4_conv": 16 * 6 + 4 * 18 + 8 * 42,  # 504
    "wallace4x4_mux":  16 * 6 + 4 * 18 + 8 * 38,  # 472
    "wallace4x4_tg":   16 * 6 + 4 * 18 + 8 * 20,  # 328
}


def extract_subckts_from_si(si_netlist: Path, wrap_top: str | None = None,
                            top_ports: str = "") -> str:
    """
    Read a Virtuoso `si` netlist file and return clean Spectre subckt definitions.
    If `wrap_top` is given, wrap the trailing top-level instances into `subckt <wrap_top> ...`.
    """
    lines = si_netlist.read_text().splitlines()
    subckts: list[str] = []
    top_lines: list[str] = []
    in_sub = False
    for ln in lines:
        s = ln.strip()
        if s.startswith("subckt "):
            in_sub = True
        if in_sub:
            subckts.append(ln)
            if s.startswith("ends "):
                in_sub = False
        else:
            # Skip comments/blank before first top instance, collect top instances
            if s and not s.startswith("//"):
                top_lines.append(ln)
    body = "\n".join(subckts)
    if wrap_top and top_lines:
        body += f"\n\nsubckt {wrap_top} {top_ports}\n"
        body += "\n".join("    " + l if not l.startswith(" ") else l for l in top_lines)
        body += f"\nends {wrap_top}\n"
    return body


def build_shared_subckt_include() -> Path:
    """Create spice/wallace4x4_subckts.scs combining all Virtuoso si-exported subcircuits."""
    # fa_conv contains inv, xor2, nand2, and2, nor2, or2, plus fa_conv top lines
    # fa_mux contains inv, xor2, mux2_cmos, plus fa_mux top lines
    # fa_tg contains inv, plus fa_tg top lines
    # si_conv/si_mux/si_tg contain half_adder + top instances
    conv_text = extract_subckts_from_si(
        SPICE_DIR / "si_conv" / "netlist",
        wrap_top="wallace4x4_conv",
        top_ports="A0 A1 A2 A3 B0 B1 B2 B3 P0 P1 P2 P3 P4 P5 P6 P7 VDD VSS",
    )
    mux_text = extract_subckts_from_si(
        SPICE_DIR / "si_mux" / "netlist",
        wrap_top="wallace4x4_mux",
        top_ports="A0 A1 A2 A3 B0 B1 B2 B3 P0 P1 P2 P3 P4 P5 P6 P7 VDD VSS",
    )
    tg_text = extract_subckts_from_si(
        SPICE_DIR / "si_tg" / "netlist",
        wrap_top="wallace4x4_tg",
        top_ports="A0 A1 A2 A3 B0 B1 B2 B3 P0 P1 P2 P3 P4 P5 P6 P7 VDD VSS",
    )

    # Deduplicate subckt blocks by subckt name
    seen: set[str] = set()
    unique_blocks: list[str] = []
    for chunk in (conv_text, mux_text, tg_text):
        cur: list[str] = []
        cur_name: str | None = None
        for ln in chunk.splitlines():
            s = ln.strip()
            if s.startswith("subckt "):
                cur_name = s.split()[1]
                cur = [ln]
            elif cur_name is not None:
                cur.append(ln)
                if s.startswith("ends "):
                    if cur_name not in seen:
                        seen.add(cur_name)
                        unique_blocks.append("\n".join(cur))
                    cur_name = None
                    cur = []

    out_scs = SPICE_DIR / "wallace4x4_subckts.scs"
    out_scs.write_text(
        "// Auto-generated from Virtuoso `si` netlists (wallace4x4_lib)\n"
        + "\n\n".join(unique_blocks)
        + "\n"
    )
    return out_scs


def run_spectre(deck_path: Path, raw_dir: Path, log_path: Path) -> None:
    """Invoke Cadence Spectre 21.1 (+aps, psfascii) via /home/install/cshrc."""
    raw_dir.mkdir(parents=True, exist_ok=True)
    cmd = (
        f"source /home/install/cshrc >& /dev/null; "
        f"cd {deck_path.parent}; "
        f"spectre +aps -format psfascii -raw {raw_dir} {deck_path.name} +log {log_path.name}"
    )
    res = subprocess.run(["tcsh", "-c", cmd], capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(
            f"Spectre failed ({deck_path.name}): rc={res.returncode}\n"
            f"STDOUT:\n{res.stdout[-1200:]}\nSTDERR:\n{res.stderr[-1200:]}"
        )


def pwl_string(events: list[tuple[float, int]], vdd: float, t_edge: float = 50e-12) -> str:
    """Convert [(t_ns, bit), ...] step schedule into Spectre PWL pairs (time in seconds)."""
    pts: list[tuple[float, float]] = [(0.0, events[0][1] * vdd)]
    prev_bit = events[0][1]
    for t_ns, bit in events[1:]:
        t_s = t_ns * 1e-9
        if bit != prev_bit:
            pts.append((t_s, prev_bit * vdd))
            pts.append((t_s + t_edge, bit * vdd))
        else:
            pts.append((t_s, bit * vdd))
        prev_bit = bit
    return " ".join(f"{t:.6e} {v:.4f}" for t, v in pts)


def crossing_time(t: np.ndarray, sig: np.ndarray, t_start: float, t_end: float,
                  v_th: float, want_val: int) -> float | None:
    """Return exact interpolated 50%-crossing time within [t_start, t_end]."""
    mask = (t >= t_start) & (t <= t_end)
    ts = t[mask]
    vs = sig[mask]
    if len(ts) < 2:
        return None
    if want_val == 1:
        if vs[0] >= v_th:
            return ts[0]
        idx = np.where(vs >= v_th)[0]
    else:
        if vs[0] <= v_th:
            return ts[0]
        idx = np.where(vs <= v_th)[0]
    if len(idx) == 0:
        return None
    k = idx[0]
    if k == 0:
        return float(ts[0])
    v0, v1 = vs[k - 1], vs[k]
    if v1 == v0:
        return float(ts[k])
    frac = (v_th - v0) / (v1 - v0)
    return float(ts[k - 1] + frac * (ts[k] - ts[k - 1]))


def measure_fa(subckt_file: Path, fa_cell: str, corner: str = "NN",
               temp: float = 27.0, vdd: float = 1.2,
               make_plot_data: bool = False) -> dict:
    """Simulate a Full Adder across transitions covering all 8 input combinations."""
    run_dir = SPICE_DIR / f"run_{fa_cell}_{corner}_T{int(temp)}_V{vdd:.2f}".replace(".", "p")
    run_dir.mkdir(parents=True, exist_ok=True)

    # Sequence covering all 8 states plus multi-bit & single-bit transitions (5 ns per step)
    seq = [
        (0, 0, 0),  # 0
        (0, 0, 1),  # Cin: 0->1 (Sum 0->1)
        (0, 1, 1),  # B: 0->1   (Sum 1->0, Cout 0->1)
        (0, 1, 0),  # Cin: 1->0 (Sum 0->1, Cout 1->0)
        (1, 1, 0),  # A: 0->1   (Sum 1->0, Cout 0->1)
        (1, 1, 1),  # Cin: 0->1 (Sum 0->1)
        (1, 0, 1),  # B: 1->0   (Sum 1->0)
        (1, 0, 0),  # Cin: 1->0 (Sum 0->1, Cout 1->0)
        (0, 0, 0),  # A: 1->0   (Sum 1->0)
        (1, 1, 1),  # 000->111
        (0, 0, 0),  # 111->000
        (0, 1, 0),  # 000->010
        (1, 0, 1),  # 010->101
    ]
    step_ns = 5.0
    ev_a = [(i * step_ns, s[0]) for i, s in enumerate(seq)]
    ev_b = [(i * step_ns, s[1]) for i, s in enumerate(seq)]
    ev_c = [(i * step_ns, s[2]) for i, s in enumerate(seq)]
    t_stop_ns = len(seq) * step_ns

    deck = run_dir / "tb.scs"
    deck.write_text(f"""// FA characterization deck: {fa_cell}
simulator lang=spectre
global 0
include "{MODELS_SCS}" section={corner}
include "{subckt_file}"

parameters vdd_val={vdd}
V_VDD (VDD 0) vsource dc=vdd_val type=dc
V_A   (A   0) vsource type=pwl wave=[ {pwl_string(ev_a, vdd)} ]
V_B   (B   0) vsource type=pwl wave=[ {pwl_string(ev_b, vdd)} ]
V_CIN (CIN 0) vsource type=pwl wave=[ {pwl_string(ev_c, vdd)} ]

I_DUT (A B CIN COUT SUM VDD 0) {fa_cell}
C_SUM  (SUM  0) capacitor c=10f
C_COUT (COUT 0) capacitor c=10f

save A B CIN SUM COUT V_VDD:p
temp_opt options temp={temp} tnom=27
dcOp dc
tran1 tran stop={t_stop_ns}n maxstep=10p
""")
    raw_dir = run_dir / "raw"
    run_spectre(deck, raw_dir, run_dir / "spectre.log")

    tran = read_psf_ascii(raw_dir / "tran1.tran.tran")
    dc = read_psf_ascii(raw_dir / "dcOp.dc")
    t = np.asarray(tran["time"], dtype=float)
    v_sum = np.asarray(tran["SUM"], dtype=float)
    v_cout = np.asarray(tran["COUT"], dtype=float)
    i_vdd = np.asarray(tran["V_VDD:p"], dtype=float)  # current leaving + node is negative

    # Verify logic levels at end of every 5ns slot
    v_th = 0.5 * vdd
    pass_cnt = 0
    delays_sum: list[float] = []
    delays_cout: list[float] = []

    for idx, (a, b, c) in enumerate(seq):
        t_sample = (idx * step_ns + 4.5) * 1e-9
        k_s = int(np.searchsorted(t, t_sample))
        k_s = min(k_s, len(t) - 1)
        exp_sum = a ^ b ^ c
        exp_cout = (a & b) | (b & c) | (c & a)
        got_sum = 1 if v_sum[k_s] > v_th else 0
        got_cout = 1 if v_cout[k_s] > v_th else 0
        if got_sum == exp_sum and got_cout == exp_cout:
            pass_cnt += 1

        if idx > 0:
            pa, pb, pc = seq[idx - 1]
            prev_sum = pa ^ pb ^ pc
            prev_cout = (pa & pb) | (pb & pc) | (pc & pa)
            t0 = idx * step_ns * 1e-9 + 25e-12  # 50% point of 50ps input edge
            t1 = (idx * step_ns + 4.5) * 1e-9
            if exp_sum != prev_sum:
                tc = crossing_time(t, v_sum, t0 - 25e-12, t1, v_th, exp_sum)
                if tc is not None:
                    delays_sum.append(max(0.0, tc - t0))
            if exp_cout != prev_cout:
                tc = crossing_time(t, v_cout, t0 - 25e-12, t1, v_th, exp_cout)
                if tc is not None:
                    delays_cout.append(max(0.0, tc - t0))

    assert pass_cnt == len(seq), f"{fa_cell} failed functional check ({pass_cnt}/{len(seq)})"

    # Average power via trapezoidal integration over time
    p_inst = -i_vdd * vdd
    p_avg_w = float(np.trapz(p_inst, t) / (t[-1] - t[0]))
    p_leak_w = float(-float(dc["V_VDD:p"]) * vdd)
    p_dyn_w = max(0.0, p_avg_w - p_leak_w)

    tpd_sum_ps = max(delays_sum) * 1e12 if delays_sum else 0.0
    tpd_cout_ps = max(delays_cout) * 1e12 if delays_cout else 0.0
    tpd_worst_ps = max(tpd_sum_ps, tpd_cout_ps)
    p_avg_uw = p_avg_w * 1e6
    pdp_fj = p_avg_uw * (tpd_worst_ps / 1000.0)

    res = {
        "cell": fa_cell,
        "corner": corner,
        "temp_c": temp,
        "vdd_v": vdd,
        "transistors": FA_TCOUNT[fa_cell],
        "vectors_pass": f"{pass_cnt}/{len(seq)}",
        "tpd_sum_ps": round(tpd_sum_ps, 2),
        "tpd_cout_ps": round(tpd_cout_ps, 2),
        "tpd_worst_ps": round(tpd_worst_ps, 2),
        "p_avg_uw": round(p_avg_uw, 4),
        "p_leak_nw": round(p_leak_w * 1e9, 4),
        "p_dyn_uw": round(p_dyn_w * 1e6, 4),
        "pdp_fj": round(pdp_fj, 4),
    }
    if make_plot_data:
        res["_wave"] = {
            "t_ns": t * 1e9,
            "A": np.asarray(tran["A"], dtype=float),
            "B": np.asarray(tran["B"], dtype=float),
            "CIN": np.asarray(tran["CIN"], dtype=float),
            "SUM": v_sum,
            "COUT": v_cout,
        }
    return res


def measure_multiplier(subckt_file: Path, mult_cell: str, corner: str = "NN",
                       temp: float = 27.0, vdd: float = 1.2,
                       exhaustive: bool = True) -> dict:
    """
    Simulate 4x4 multiplier in Spectre:
      - If exhaustive=True: runs all 256 vectors (5ns/vector = 1280ns) for 100% functional
        verification & average power, PLUS a fine-timestep critical-path burst for delay.
      - Always runs the fine-timestep critical-path burst for corner/VDD sweeps.
    """
    run_dir = SPICE_DIR / f"run_{mult_cell}_{corner}_T{int(temp)}_V{vdd:.2f}".replace(".", "p")
    run_dir.mkdir(parents=True, exist_ok=True)

    # Critical-path transition vectors (exercising worst-case Wallace & CPA carry propagation)
    crit_vecs = [
        (0, 0),
        (15, 15),  # 0*0 -> 15*15 (225)
        (15, 1),   # 225 -> 15
        (15, 15),  # 15 -> 225 (ripple across CPA)
        (0, 15),
        (15, 7),   # -> 105
        (15, 15),  # -> 225
        (7, 15),   # -> 105
        (8, 15),   # -> 120
        (14, 14),  # -> 196
        (13, 11),  # -> 143
        (0, 0),
    ]

    def write_mult_deck(vec_list: list[tuple[int, int]], step_ns: float,
                        maxstep: str, deck_name: str, sim_suffix: str) -> tuple[Path, Path]:
        ev_a = [[] for _ in range(4)]
        ev_b = [[] for _ in range(4)]
        for k, (av, bv) in enumerate(vec_list):
            t_ns = k * step_ns
            for bit in range(4):
                ev_a[bit].append((t_ns, (av >> bit) & 1))
                ev_b[bit].append((t_ns, (bv >> bit) & 1))

        pwl_lines = []
        for bit in range(4):
            pwl_lines.append(f"V_A{bit} (A{bit} 0) vsource type=pwl wave=[ {pwl_string(ev_a[bit], vdd)} ]")
        for bit in range(4):
            pwl_lines.append(f"V_B{bit} (B{bit} 0) vsource type=pwl wave=[ {pwl_string(ev_b[bit], vdd)} ]")

        caps = "\n".join(f"C_P{b} (P{b} 0) capacitor c=10f" for b in range(8))
        dpath = run_dir / deck_name
        raw_p = run_dir / f"raw_{sim_suffix}"
        dpath.write_text(f"""// Multiplier characterization deck: {mult_cell}
simulator lang=spectre
global 0
include "{MODELS_SCS}" section={corner}
include "{subckt_file}"

parameters vdd_val={vdd}
V_VDD (VDD 0) vsource dc=vdd_val type=dc
{chr(10).join(pwl_lines)}

I_DUT (A0 A1 A2 A3 B0 B1 B2 B3 P0 P1 P2 P3 P4 P5 P6 P7 VDD 0) {mult_cell}
{caps}

save P0 P1 P2 P3 P4 P5 P6 P7 V_VDD:p
temp_opt options temp={temp} tnom=27
dcOp dc
tran1 tran stop={len(vec_list) * step_ns}n maxstep={maxstep}
""")
        return dpath, raw_p

    # 1. Fine critical-path timing & power simulation
    d_crit, raw_crit = write_mult_deck(crit_vecs, 5.0, "15p", "tb_crit.scs", "crit")
    run_spectre(d_crit, raw_crit, run_dir / "spectre_crit.log")
    tran_c = read_psf_ascii(raw_crit / "tran1.tran.tran")
    dc_c = read_psf_ascii(raw_crit / "dcOp.dc")
    tc = np.asarray(tran_c["time"], dtype=float)
    ic_vdd = np.asarray(tran_c["V_VDD:p"], dtype=float)
    p_crit_w = np.asarray([tran_c[f"P{b}"] for b in range(8)], dtype=float)

    v_th = 0.5 * vdd
    delays_ps: list[float] = []
    crit_pass = 0
    for idx, (av, bv) in enumerate(crit_vecs):
        exp = av * bv
        t_samp = (idx * 5.0 + 4.5) * 1e-9
        ks = min(int(np.searchsorted(tc, t_samp)), len(tc) - 1)
        got = sum(((1 if p_crit_w[b, ks] > v_th else 0) << b) for b in range(8))
        if got == exp:
            crit_pass += 1
        if idx > 0:
            prev_exp = crit_vecs[idx - 1][0] * crit_vecs[idx - 1][1]
            t0 = idx * 5.0 * 1e-9 + 25e-12
            t1 = (idx * 5.0 + 4.5) * 1e-9
            for b in range(8):
                nb = (exp >> b) & 1
                pb = (prev_exp >> b) & 1
                if nb != pb:
                    cross = crossing_time(tc, p_crit_w[b], t0 - 25e-12, t1, v_th, nb)
                    if cross is not None:
                        delays_ps.append(max(0.0, cross - t0) * 1e12)

    assert crit_pass == len(crit_vecs), f"{mult_cell} crit failed ({crit_pass}/{len(crit_vecs)})"

    # 2. Optional exhaustive 256-vector verification & full-sweep average power
    exh_str = f"{crit_pass}/{len(crit_vecs)}"
    p_avg_w = float(np.trapz(-ic_vdd * vdd, tc) / (tc[-1] - tc[0]))
    if exhaustive:
        all_vecs = [(a, b) for a in range(16) for b in range(16)]
        d_exh, raw_exh = write_mult_deck(all_vecs, 4.0, "100p", "tb_exh.scs", "exh")
        run_spectre(d_exh, raw_exh, run_dir / "spectre_exh.log")
        tran_e = read_psf_ascii(raw_exh / "tran1.tran.tran")
        te = np.asarray(tran_e["time"], dtype=float)
        ie_vdd = np.asarray(tran_e["V_VDD:p"], dtype=float)
        p_exh_w = np.asarray([tran_e[f"P{b}"] for b in range(8)], dtype=float)
        exh_pass = 0
        for idx, (av, bv) in enumerate(all_vecs):
            exp = av * bv
            ks = min(int(np.searchsorted(te, (idx * 4.0 + 3.6) * 1e-9)), len(te) - 1)
            got = sum(((1 if p_exh_w[b, ks] > v_th else 0) << b) for b in range(8))
            if got == exp:
                exh_pass += 1
        assert exh_pass == 256, f"{mult_cell} exhaustive failed ({exh_pass}/256)"
        exh_str = f"{exh_pass}/256"
        p_avg_w = float(np.trapz(-ie_vdd * vdd, te) / (te[-1] - te[0]))

    p_leak_w = float(-float(dc_c["V_VDD:p"]) * vdd)
    p_dyn_w = max(0.0, p_avg_w - p_leak_w)
    tpd_worst_ps = max(delays_ps) if delays_ps else 0.0
    p_avg_uw = p_avg_w * 1e6
    pdp_fj = p_avg_uw * (tpd_worst_ps / 1000.0)
    edp_fj_ns = pdp_fj * (tpd_worst_ps / 1000.0)

    return {
        "cell": mult_cell,
        "corner": corner,
        "temp_c": temp,
        "vdd_v": vdd,
        "transistors": MULT_TCOUNT[mult_cell],
        "vectors_pass": exh_str,
        "tpd_worst_ps": round(tpd_worst_ps, 2),
        "p_avg_uw": round(p_avg_uw, 4),
        "p_leak_nw": round(p_leak_w * 1e9, 4),
        "p_dyn_uw": round(p_dyn_w * 1e6, 4),
        "pdp_fj": round(pdp_fj, 4),
        "edp_fj_ns": round(edp_fj_ns, 4),
    }


def plot_fa_waveforms(fa_waves: list[dict], out_png: Path) -> None:
    """Plot transient waveforms of A, B, CIN, and SUM/COUT for all 3 FAs."""
    fig, axes = plt.subplots(5, 1, figsize=(12, 8.6), dpi=180)
    w0 = fa_waves[0]["_wave"]
    t = w0["t_ns"]

    axes[0].plot(t, w0["A"], label="A", lw=1.6, color="#2980b9")
    axes[0].plot(t, w0["B"] + 1.4, label="B (+1.4V)", lw=1.6, color="#8e44ad")
    axes[0].plot(t, w0["CIN"] + 2.8, label="CIN (+2.8V)", lw=1.6, color="#16a085")
    axes[0].set_ylabel("Inputs (V)", fontweight="bold")
    axes[0].set_xlim(0.0, float(t[-1]))
    axes[0].legend(loc="upper right", ncol=3, fontsize=8.5)
    axes[0].grid(alpha=0.3)

    colors = {"fa_conv": "#c0392b", "fa_mux": "#2980b9", "fa_tg": "#27ae60"}
    for idx, res in enumerate(fa_waves):
        c = colors[res["cell"]]
        w = res["_wave"]
        ax = axes[idx + 1]
        ax.plot(w["t_ns"], w["SUM"], lw=1.5, color=c, label=f"{res['cell']} SUM")
        ax.plot(w["t_ns"], w["COUT"] + 1.4, lw=1.5, ls="--", color="#2c3e50", label="COUT (+1.4V)")
        ax.set_ylabel(res["cell"], fontweight="bold")
        ax.set_xlim(0.0, float(t[-1]))
        ax.legend(loc="upper right", ncol=2, fontsize=8.5)
        ax.grid(alpha=0.3)

    # Bottom zoomed comparison around t=9.9..10.5ns (transition 011 -> 010)
    ax_z = axes[4]
    for res in fa_waves:
        w = res["_wave"]
        m = (w["t_ns"] >= 9.95) & (w["t_ns"] <= 10.55)
        ax_z.plot(w["t_ns"][m], w["SUM"][m], lw=2.0, color=colors[res["cell"]], label=f"{res['cell']} SUM")
    ax_z.set_xlim(9.95, 10.55)
    ax_z.set_ylabel("Zoom SUM (V)", fontweight="bold")
    ax_z.set_xlabel("Time (ns)", fontweight="bold")
    ax_z.set_title("Zoom on Transition (011 -> 010 at t=10.0 ns)", fontsize=9.5)
    ax_z.legend(loc="lower right", ncol=3, fontsize=8.5)
    ax_z.grid(alpha=0.3)

    axes[0].set_title("GPDK090 Spectre Transient Simulation: fa_conv vs fa_mux vs fa_tg (VDD=1.2V, NN, 27°C)",
                      fontsize=12, fontweight="bold")
    plt.tight_layout()
    fig.savefig(out_png, dpi=180)
    plt.close(fig)


def plot_comparison_bars(mult_rows: list[dict], out_png: Path) -> None:
    """Plot Delay, Power, PDP, and Transistor Count bar chart for the 3 4x4 multipliers."""
    names = [r["cell"].replace("wallace4x4_", "").upper() for r in mult_rows]
    delays = [r["tpd_worst_ps"] for r in mult_rows]
    powers = [r["p_avg_uw"] for r in mult_rows]
    pdps = [r["pdp_fj"] for r in mult_rows]
    tcnts = [r["transistors"] for r in mult_rows]
    cols = ["#e74c3c", "#3498db", "#2ecc71"]

    fig, axes = plt.subplots(1, 4, figsize=(13.5, 4.0), dpi=180)
    metrics = [
        ("Worst-Case Delay (ps)", delays),
        ("Average Power (µW)", powers),
        ("PDP (fJ)", pdps),
        ("Transistor Count", tcnts),
    ]
    for ax, (title, vals) in zip(axes, metrics):
        bars = ax.bar(names, vals, color=cols, edgecolor="black", linewidth=0.8)
        ax.set_title(title, fontsize=10.5, fontweight="bold")
        ax.grid(axis="y", alpha=0.3)
        for b, v in zip(bars, vals):
            ax.text(b.get_x() + b.get_width() / 2, v * 1.02, f"{v:.1f}" if isinstance(v, float) else f"{v}",
                    ha="center", va="bottom", fontsize=8.5, fontweight="bold")
        ax.set_ylim(0, max(vals) * 1.18)

    fig.suptitle("4x4 Wallace Tree Multiplier Spectre Comparison (GPDK090, 1.2V, NN, 27°C)",
                 fontsize=12.5, fontweight="bold")
    plt.tight_layout()
    fig.savefig(out_png, dpi=180)
    plt.close(fig)


def write_csv(path: Path, rows: list[dict]) -> None:
    clean = [{k: v for k, v in r.items() if not k.startswith("_")} for r in rows]
    with path.open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(clean[0].keys()))
        w.writeheader()
        w.writerows(clean)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--stage", choices=["all", "fa", "mult", "sweep"], default="all")
    args = parser.parse_args()

    RES_DIR.mkdir(parents=True, exist_ok=True)
    subckt_file = build_shared_subckt_include()
    print(f"[INFO] Built {subckt_file}")

    fa_rows: list[dict] = []
    mult_rows: list[dict] = []
    sweep_rows: list[dict] = []

    if args.stage in ("all", "fa"):
        for c in ("fa_conv", "fa_mux", "fa_tg"):
            r = measure_fa(subckt_file, c, "NN", 27.0, 1.2, make_plot_data=True)
            fa_rows.append(r)
            print("[FA]", {k: v for k, v in r.items() if not k.startswith("_")})
        write_csv(RES_DIR / "spectre_fa_comparison.csv", fa_rows)
        plot_fa_waveforms(fa_rows, RES_DIR / "spectre_fa_waveforms.png")

    if args.stage in ("all", "mult"):
        for c in ("wallace4x4_conv", "wallace4x4_mux", "wallace4x4_tg"):
            r = measure_multiplier(subckt_file, c, "NN", 27.0, 1.2, exhaustive=True)
            mult_rows.append(r)
            print("[MULT]", r)
        write_csv(RES_DIR / "spectre_mult_comparison.csv", mult_rows)
        plot_comparison_bars(mult_rows, RES_DIR / "spectre_comparison_bars.png")

    if args.stage in ("all", "sweep"):
        # Corner/Temp sweep at 1.2V + VDD sweep at NN/27C across all 3 multipliers
        pts = [
            ("NN", 27.0, 1.2),
            ("SS", 125.0, 1.2),
            ("FF", 0.0, 1.2),
            ("SF", 27.0, 1.2),
            ("FS", 27.0, 1.2),
            ("NN", 27.0, 0.9),
            ("NN", 27.0, 1.0),
            ("NN", 27.0, 1.4),
        ]
        for corner, temp, vdd in pts:
            for c in ("wallace4x4_conv", "wallace4x4_mux", "wallace4x4_tg"):
                r = measure_multiplier(subckt_file, c, corner, temp, vdd, exhaustive=False)
                sweep_rows.append(r)
                print("[SWEEP]", r)
        write_csv(RES_DIR / "spectre_corners_vdd.csv", sweep_rows)

    # Write combined Markdown summary when 'all'
    if args.stage == "all":
        lines = [
            "# Phase 4: GPDK090 Transistor-Level Spectre Simulation Results\n",
            "Nominal condition: **Corner = NN, VDD = 1.2 V, Temp = 27 °C, C_load = 10 fF/output, L = 100 nm**.\n",
            "## 1. Full Adder Comparison (`fa_conv` vs `fa_mux` vs `fa_tg`)\n",
            "| Cell | Transistors | Vectors | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | Dynamic Power (µW) | PDP (fJ) | ΔDelay vs Conv | ΔPower vs Conv | ΔPDP vs Conv |",
            "| --- | ---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
        ]
        fbase = fa_rows[0]
        for r in fa_rows:
            dd = ((r["tpd_worst_ps"] - fbase["tpd_worst_ps"]) / fbase["tpd_worst_ps"]) * 100.0
            dp = ((r["p_avg_uw"] - fbase["p_avg_uw"]) / fbase["p_avg_uw"]) * 100.0
            dpdp = ((r["pdp_fj"] - fbase["pdp_fj"]) / fbase["pdp_fj"]) * 100.0
            lines.append(
                f"| `{r['cell']}` | {r['transistors']} | {r['vectors_pass']} | {r['tpd_worst_ps']:.2f} | "
                f"{r['p_avg_uw']:.4f} | {r['p_leak_nw']:.4f} | {r['p_dyn_uw']:.4f} | {r['pdp_fj']:.4f} | "
                f"{dd:+.2f}% | {dp:+.2f}% | {dpdp:+.2f}% |"
            )

        lines += [
            "\n## 2. 4×4 Wallace Multiplier Comparison (256 Exhaustive Vectors Verified)\n",
            "| Multiplier | Transistors | Exhaustive | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | Dynamic Power (µW) | PDP (fJ) | EDP (fJ·ns) | ΔDelay vs Conv | ΔPower vs Conv | ΔPDP vs Conv |",
            "| --- | ---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
        ]
        mbase = mult_rows[0]
        for r in mult_rows:
            dd = ((r["tpd_worst_ps"] - mbase["tpd_worst_ps"]) / mbase["tpd_worst_ps"]) * 100.0
            dp = ((r["p_avg_uw"] - mbase["p_avg_uw"]) / mbase["p_avg_uw"]) * 100.0
            dpdp = ((r["pdp_fj"] - mbase["pdp_fj"]) / mbase["pdp_fj"]) * 100.0
            lines.append(
                f"| `{r['cell']}` | {r['transistors']} | {r['vectors_pass']} | {r['tpd_worst_ps']:.2f} | "
                f"{r['p_avg_uw']:.4f} | {r['p_leak_nw']:.4f} | {r['p_dyn_uw']:.4f} | {r['pdp_fj']:.4f} | {r['edp_fj_ns']:.4f} | "
                f"{dd:+.2f}% | {dp:+.2f}% | {dpdp:+.2f}% |"
            )

        lines += [
            "\n## 3. Process Corner, Temperature & VDD Sweep (Critical-Path Burst)\n",
            "| Design | Corner | Temp (°C) | VDD (V) | Pass | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) |",
            "| --- | :---: | ---: | ---: | :---: | ---: | ---: | ---: | ---: |",
        ]
        for r in sweep_rows:
            lines.append(
                f"| `{r['cell']}` | {r['corner']} | {r['temp_c']:.0f} | {r['vdd_v']:.1f} | {r['vectors_pass']} | "
                f"{r['tpd_worst_ps']:.2f} | {r['p_avg_uw']:.4f} | {r['p_leak_nw']:.4f} | {r['pdp_fj']:.4f} |"
            )

        (RES_DIR / "spectre_summary.md").write_text("\n".join(lines) + "\n")
        print(f"[INFO] Wrote {RES_DIR / 'spectre_summary.md'}")


if __name__ == "__main__":
    main()
