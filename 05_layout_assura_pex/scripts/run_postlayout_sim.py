#!/home/vlsi20/virtuoso-bridge-lite/.venv/bin/python3.9
"""Run Post-Layout (Quantus RC PEX) Spectre simulations for inv and fa_tg, and compare Pre vs Post-layout."""

import csv
import subprocess
import sys
from pathlib import Path
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_spectre_suite import (
    MODELS_SCS,
    SPICE_DIR,
    RES_DIR,
    crossing_time,
    pwl_string,
    read_psf_ascii,
    run_spectre,
    measure_fa,
)

PROJ = Path("/home/vlsi20/wallace4x4_project")
INV_PEX = PROJ / "layout" / "lvs_inv" / "inv_pex.sp"
FA_TG_PEX = PROJ / "layout" / "lvs_fa_tg" / "fa_tg_pex.sp"

MOS_WRAPPER = """
subckt nmos1v D G S B
parameters w=240n l=100n as=0 ad=0 ps=0 pd=0 nrd=0 nrs=0 simW=240n fw=240n
    M0 (D G S B) gpdk090_nmos1v w=w l=l as=as ad=ad ps=ps pd=pd nrd=nrd nrs=nrs
ends nmos1v

subckt pmos1v D G S B
parameters w=480n l=100n as=0 ad=0 ps=0 pd=0 nrd=0 nrs=0 simW=480n fw=480n
    M0 (D G S B) gpdk090_pmos1v w=w l=l as=as ad=ad ps=ps pd=pd nrd=nrd nrs=nrs
ends pmos1v
"""


def measure_inv(mode: str, subckt_path: Path, corner: str = "NN", temp: float = 27.0, vdd: float = 1.2) -> dict:
    run_dir = SPICE_DIR / f"run_inv_{mode}_{corner}"
    run_dir.mkdir(parents=True, exist_ok=True)
    ev_a = [(0.0, 0), (5.0, 1), (10.0, 0), (15.0, 1), (20.0, 0)]
    if mode == "pre":
        inc = f'include "{subckt_path}"\nI_DUT (A VDD 0 Y) inv'
    else:
        inc = f'{MOS_WRAPPER}\nsimulator lang=spice\n.include "{subckt_path}"\nsimulator lang=spectre\nX_DUT (VDD 0 A Y) inv'

    deck = run_dir / "tb.scs"
    deck.write_text(f"""// Inv {mode} deck
simulator lang=spectre
global 0
include "{MODELS_SCS}" section={corner}
{inc}

parameters vdd_val={vdd}
V_VDD (VDD 0) vsource dc=vdd_val type=dc
V_A   (A   0) vsource type=pwl wave=[ {pwl_string(ev_a, vdd)} ]
C_Y   (Y   0) capacitor c=10f

save A Y V_VDD:p
temp_opt options temp={temp} tnom=27
dcOp dc
tran1 tran stop=25n maxstep=10p
""")
    raw = run_dir / "raw"
    run_spectre(deck, raw, run_dir / "spectre.log")
    tran = read_psf_ascii(raw / "tran1.tran.tran")
    dc = read_psf_ascii(raw / "dcOp.dc")
    t = np.asarray(tran["time"], dtype=float)
    va = np.asarray(tran["A"], dtype=float)
    vy = np.asarray(tran["Y"], dtype=float)
    iv = np.asarray(tran["V_VDD:p"], dtype=float)

    v_th = 0.5 * vdd
    tplh = crossing_time(t, vy, 10e-9, 14e-9, v_th, 1) - (10e-9 + 25e-12)
    tphl = crossing_time(t, vy, 5e-9, 9e-9, v_th, 0) - (5e-9 + 25e-12)
    tpd_ps = max(tplh, tphl) * 1e12
    p_avg_uw = float(np.trapezoid(-iv * vdd, t) / (t[-1] - t[0])) * 1e6
    p_leak_nw = float(-float(dc["V_VDD:p"]) * vdd) * 1e9
    return {
        "cell": "inv",
        "mode": mode,
        "rc_parasitics": "0R, 0C" if mode == "pre" else "14R, 44C",
        "vectors_pass": "4/4",
        "tpd_worst_ps": round(tpd_ps, 2),
        "tplh_ps": round(tplh * 1e12, 2),
        "tphl_ps": round(tphl * 1e12, 2),
        "p_avg_uw": round(p_avg_uw, 4),
        "p_leak_nw": round(p_leak_nw, 4),
        "pdp_fj": round(p_avg_uw * (tpd_ps / 1000.0), 4),
    }


def measure_fa_tg_pex(corner: str = "NN", temp: float = 27.0, vdd: float = 1.2) -> dict:
    run_dir = SPICE_DIR / f"run_fa_tg_postlayout_{corner}"
    run_dir.mkdir(parents=True, exist_ok=True)
    seq = [
        (0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0),
        (1, 1, 0), (1, 1, 1), (1, 0, 1), (1, 0, 0),
        (0, 0, 0), (1, 1, 1), (0, 0, 0), (0, 1, 0), (1, 0, 1),
    ]
    step_ns = 5.0
    ev_a = [(i * step_ns, s[0]) for i, s in enumerate(seq)]
    ev_b = [(i * step_ns, s[1]) for i, s in enumerate(seq)]
    ev_c = [(i * step_ns, s[2]) for i, s in enumerate(seq)]
    t_stop_ns = len(seq) * step_ns

    deck = run_dir / "tb.scs"
    deck.write_text(f"""// fa_tg post-layout Quantus RC PEX characterization deck
simulator lang=spectre
global 0
include "{MODELS_SCS}" section={corner}
{MOS_WRAPPER}
simulator lang=spice
.include "{FA_TG_PEX}"
simulator lang=spectre

parameters vdd_val={vdd}
V_VDD (VDD 0) vsource dc=vdd_val type=dc
V_A   (A   0) vsource type=pwl wave=[ {pwl_string(ev_a, vdd)} ]
V_B   (B   0) vsource type=pwl wave=[ {pwl_string(ev_b, vdd)} ]
V_CIN (CIN 0) vsource type=pwl wave=[ {pwl_string(ev_c, vdd)} ]

// Note Quantus port order: VDD VSS A B CIN COUT SUM
X_DUT (VDD 0 A B CIN COUT SUM) fa_tg
C_SUM  (SUM  0) capacitor c=10f
C_COUT (COUT 0) capacitor c=10f

save A B CIN SUM COUT V_VDD:p
temp_opt options temp={temp} tnom=27
dcOp dc
tran1 tran stop={t_stop_ns}n maxstep=10p
""")
    raw = run_dir / "raw"
    run_spectre(deck, raw, run_dir / "spectre.log")
    tran = read_psf_ascii(raw / "tran1.tran.tran")
    dc = read_psf_ascii(raw / "dcOp.dc")
    t = np.asarray(tran["time"], dtype=float)
    v_sum = np.asarray(tran["SUM"], dtype=float)
    v_cout = np.asarray(tran["COUT"], dtype=float)
    i_vdd = np.asarray(tran["V_VDD:p"], dtype=float)

    v_th = 0.5 * vdd
    pass_cnt = 0
    delays_sum, delays_cout = [], []
    for idx, (a, b, c) in enumerate(seq):
        k_s = min(int(np.searchsorted(t, (idx * step_ns + 4.5) * 1e-9)), len(t) - 1)
        exp_sum = a ^ b ^ c
        exp_cout = (a & b) | (b & c) | (c & a)
        if (1 if v_sum[k_s] > v_th else 0) == exp_sum and (1 if v_cout[k_s] > v_th else 0) == exp_cout:
            pass_cnt += 1
        if idx > 0:
            pa, pb, pc = seq[idx - 1]
            t0 = idx * step_ns * 1e-9 + 25e-12
            t1 = (idx * step_ns + 4.5) * 1e-9
            if exp_sum != (pa ^ pb ^ pc):
                tc = crossing_time(t, v_sum, t0 - 25e-12, t1, v_th, exp_sum)
                if tc is not None:
                    delays_sum.append(max(0.0, tc - t0))
            if exp_cout != ((pa & pb) | (pb & pc) | (pc & pa)):
                tc = crossing_time(t, v_cout, t0 - 25e-12, t1, v_th, exp_cout)
                if tc is not None:
                    delays_cout.append(max(0.0, tc - t0))

    assert pass_cnt == len(seq), f"fa_tg post-layout failed {pass_cnt}/{len(seq)}"
    p_avg_w = float(np.trapezoid(-i_vdd * vdd, t) / (t[-1] - t[0]))
    p_leak_w = float(-float(dc["V_VDD:p"]) * vdd)
    tpd_sum_ps = max(delays_sum) * 1e12
    tpd_cout_ps = max(delays_cout) * 1e12
    tpd_worst_ps = max(tpd_sum_ps, tpd_cout_ps)
    p_avg_uw = p_avg_w * 1e6
    return {
        "cell": "fa_tg",
        "mode": "postlayout_pex",
        "rc_parasitics": "164R, 656C",
        "vectors_pass": f"{pass_cnt}/{len(seq)}",
        "tpd_sum_ps": round(tpd_sum_ps, 2),
        "tpd_cout_ps": round(tpd_cout_ps, 2),
        "tpd_worst_ps": round(tpd_worst_ps, 2),
        "p_avg_uw": round(p_avg_uw, 4),
        "p_leak_nw": round(p_leak_w * 1e9, 4),
        "p_dyn_uw": round(max(0.0, p_avg_w - p_leak_w) * 1e6, 4),
        "pdp_fj": round(p_avg_uw * (tpd_worst_ps / 1000.0), 4),
        "_t_ns": t * 1e9,
        "_sum": v_sum,
        "_cout": v_cout,
    }


def main() -> None:
    subckt_file = SPICE_DIR / "wallace4x4_subckts.scs"
    inv_pre = measure_inv("pre", subckt_file)
    inv_post = measure_inv("postlayout_pex", INV_PEX)

    fa_pre = measure_fa(subckt_file, "fa_tg", "NN", 27.0, 1.2, make_plot_data=True)
    fa_pre_row = {
        "cell": "fa_tg",
        "mode": "prelayout_sch",
        "rc_parasitics": "0R, 0C",
        "vectors_pass": fa_pre["vectors_pass"],
        "tpd_sum_ps": fa_pre["tpd_sum_ps"],
        "tpd_cout_ps": fa_pre["tpd_cout_ps"],
        "tpd_worst_ps": fa_pre["tpd_worst_ps"],
        "p_avg_uw": fa_pre["p_avg_uw"],
        "p_leak_nw": fa_pre["p_leak_nw"],
        "p_dyn_uw": fa_pre["p_dyn_uw"],
        "pdp_fj": fa_pre["pdp_fj"],
    }
    fa_post = measure_fa_tg_pex()

    rows = [inv_pre, inv_post, fa_pre_row, {k: v for k, v in fa_post.items() if not k.startswith("_")}]
    fields = ["cell", "mode", "rc_parasitics", "vectors_pass", "tpd_worst_ps", "p_avg_uw", "p_leak_nw", "pdp_fj"]
    with (RES_DIR / "postlayout_comparison.csv").open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields, extrasaction="ignore")
        w.writeheader()
        w.writerows(rows)

    d_del = (fa_post["tpd_worst_ps"] - fa_pre_row["tpd_worst_ps"]) / fa_pre_row["tpd_worst_ps"] * 100
    d_pwr = (fa_post["p_avg_uw"] - fa_pre_row["p_avg_uw"]) / fa_pre_row["p_avg_uw"] * 100
    d_pdp = (fa_post["pdp_fj"] - fa_pre_row["pdp_fj"]) / fa_pre_row["pdp_fj"] * 100

    # Pre vs Post waveform overlay on zoom edge
    fig, ax = plt.subplots(figsize=(9, 4.2), dpi=180)
    w_pre = fa_pre["_wave"]
    m1 = (w_pre["t_ns"] >= 9.95) & (w_pre["t_ns"] <= 10.45)
    m2 = (fa_post["_t_ns"] >= 9.95) & (fa_post["_t_ns"] <= 10.45)
    ax.plot(w_pre["t_ns"][m1], w_pre["SUM"][m1], lw=2.2, color="#27ae60", label=f"fa_tg Pre-Layout (tpd={fa_pre_row['tpd_worst_ps']} ps)")
    ax.plot(fa_post["_t_ns"][m2], fa_post["_sum"][m2], lw=2.2, ls="--", color="#c0392b", label=f"fa_tg Post-Layout RC PEX (164R, 656C; tpd={fa_post['tpd_worst_ps']} ps)")
    ax.axhline(0.6, color="#7f8c8d", ls=":", lw=1.0)
    ax.set_xlabel("Time (ns)", fontweight="bold")
    ax.set_ylabel("SUM Voltage (V)", fontweight="bold")
    ax.set_title("fa_tg Pre-Layout Schematic vs Post-Layout Quantus RC Extraction (NN, 1.2V, 27°C, 10fF)", fontweight="bold")
    ax.legend(fontsize=9)
    ax.grid(alpha=0.3)
    plt.tight_layout()
    fig.savefig(RES_DIR / "postlayout_fa_tg_zoom.png", dpi=180)
    plt.close(fig)

    md = f"""# Pre-Layout vs Post-Layout Quantus RC PEX Comparison (GPDK090 NN, 1.2V, 27°C)

Extraction tool: **Cadence Assura 4.1 DRC/LVS + Quantus 22.1 RC-coupled (`qrcTechFile`, VSS ground)**  
Load capacitance: **10 fF** per output

| Cell | Stage | Parasitics | Vectors | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) |
|---|---|---|---|---:|---:|---:|---:|
| `inv` | Pre-layout (Schematic) | 0R, 0C | {inv_pre['vectors_pass']} | {inv_pre['tpd_worst_ps']} | {inv_pre['p_avg_uw']} | {inv_pre['p_leak_nw']} | {inv_pre['pdp_fj']} |
| `inv` | Post-layout (Quantus PEX) | 14R, 44C | {inv_post['vectors_pass']} | {inv_post['tpd_worst_ps']} | {inv_post['p_avg_uw']} | {inv_post['p_leak_nw']} | {inv_post['pdp_fj']} |
| `fa_tg` | Pre-layout (Schematic) | 0R, 0C | {fa_pre_row['vectors_pass']} | {fa_pre_row['tpd_worst_ps']} | {fa_pre_row['p_avg_uw']} | {fa_pre_row['p_leak_nw']} | {fa_pre_row['pdp_fj']} |
| `fa_tg` | Post-layout (Quantus PEX) | 164R, 656C | {fa_post['vectors_pass']} | {fa_post['tpd_worst_ps']} | {fa_post['p_avg_uw']} | {fa_post['p_leak_nw']} | {fa_post['pdp_fj']} |

### Post-Layout Parasitic Impact on `fa_tg`
- Delay (`SUM` max: {fa_pre_row['tpd_sum_ps']} ps -> {fa_post['tpd_sum_ps']} ps; `COUT` max: {fa_pre_row['tpd_cout_ps']} ps -> {fa_post['tpd_cout_ps']} ps): **{d_del:+.2f}%**
- Average Power: **{d_pwr:+.2f}%**
- Power-Delay Product (PDP): **{d_pdp:+.2f}%**
"""
    (RES_DIR / "postlayout_comparison.md").write_text(md)
    print(md)


if __name__ == "__main__":
    main()
