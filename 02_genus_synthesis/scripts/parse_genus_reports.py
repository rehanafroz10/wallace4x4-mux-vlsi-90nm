#!/usr/bin/env python3
"""Parse all Genus synthesis reports and generate CSV + Markdown comparison tables."""

import re
from pathlib import Path
import csv

RPT_DIR = Path("/home/vlsi20/wallace4x4_project/synthesis/reports")
RES_DIR = Path("/home/vlsi20/wallace4x4_project/results")
RES_DIR.mkdir(parents=True, exist_ok=True)

RUNS = [
    ("wallace4x4_conv",  "preserved"),
    ("wallace4x4_mux",   "preserved"),
    ("wallace4x4_dadda", "preserved"),
    ("wallace4x4_conv",  "unconstrained"),
    ("wallace4x4_mux",   "unconstrained"),
    ("wallace4x4_dadda", "unconstrained"),
]

rows = []
for top, mode in RUNS:
    tag = f"{top}_{mode}"
    area_txt  = (RPT_DIR / f"{tag}_area.rpt").read_text()
    power_txt = (RPT_DIR / f"{tag}_power.rpt").read_text()
    time_txt  = (RPT_DIR / f"{tag}_timing.rpt").read_text()
    gates_txt = (RPT_DIR / f"{tag}_gates.rpt").read_text()

    # Area & cell count from gates report total line: "total   64  320.926"
    m_gates = re.search(r"^\s*total\s+(\d+)\s+([0-9.]+)\s*$", gates_txt, re.M)
    gate_count = int(m_gates.group(1))
    area_um2 = float(m_gates.group(2))

    # Power from Subtotal line: "Subtotal  1.20496e-06  8.67083e-06  9.45985e-06  1.93356e-05"
    m_pwr = re.search(
        r"^\s*Subtotal\s+([0-9.eE+-]+)\s+([0-9.eE+-]+)\s+([0-9.eE+-]+)\s+([0-9.eE+-]+)",
        power_txt, re.M,
    )
    leak_uw = float(m_pwr.group(1)) * 1e6
    int_uw  = float(m_pwr.group(2)) * 1e6
    sw_uw   = float(m_pwr.group(3)) * 1e6
    tot_uw  = float(m_pwr.group(4)) * 1e6
    dyn_uw  = int_uw + sw_uw

    # Timing: Data Path (ps) and Slack (ps)
    m_dp = re.search(r"Data Path:-\s+([0-9.]+)", time_txt)
    m_sl = re.search(r"Slack:=\s+(-?[0-9.]+)", time_txt)
    delay_ps = float(m_dp.group(1))
    slack_ps = float(m_sl.group(1))

    # PDP (fJ = uW * ns = uW * ps / 1000) and EDP (fJ * ns = PDP * ps / 1000)
    pdp_fj = tot_uw * (delay_ps / 1000.0)
    edp_fj_ns = pdp_fj * (delay_ps / 1000.0)

    rows.append({
        "design": top,
        "mode": mode,
        "gate_count": gate_count,
        "area_um2": round(area_um2, 3),
        "delay_ps": round(delay_ps, 1),
        "slack_ps": round(slack_ps, 1),
        "leakage_uw": round(leak_uw, 4),
        "dynamic_uw": round(dyn_uw, 4),
        "total_power_uw": round(tot_uw, 4),
        "pdp_fj": round(pdp_fj, 4),
        "edp_fj_ns": round(edp_fj_ns, 4),
    })

csv_path = RES_DIR / "synthesis_comparison.csv"
with csv_path.open("w", newline="") as f:
    writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    writer.writeheader()
    writer.writerows(rows)

# Build Markdown table with % delta vs wallace4x4_conv per mode
md_lines = [
    "# Phase 3: Cadence Genus Synthesis Comparison (`gsclib090/typical.lib`, 1.0 V, 25 °C)\n",
    "Virtual clock period = 5.0 ns, `input_delay` = 0.5 ns, `output_delay` = 0.5 ns, `load` = 20 fF, `input_transition` = 0.1 ns.\n",
    "## Summary Table (All 6 Runs)\n",
    "| Design | Mode | Gates | Area (µm²) | Delay (ps) | Slack (ps) | Leakage (µW) | Dynamic (µW) | Total Power (µW) | PDP (fJ) | EDP (fJ·ns) | ΔArea vs Conv | ΔDelay vs Conv | ΔPower vs Conv |",
    "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
]

by_mode = {m: {r["design"]: r for r in rows if r["mode"] == m} for m in ("preserved", "unconstrained")}
for r in rows:
    base = by_mode[r["mode"]]["wallace4x4_conv"]
    da = ((r["area_um2"] - base["area_um2"]) / base["area_um2"]) * 100.0
    dd = ((r["delay_ps"] - base["delay_ps"]) / base["delay_ps"]) * 100.0
    dp = ((r["total_power_uw"] - base["total_power_uw"]) / base["total_power_uw"]) * 100.0
    md_lines.append(
        f"| `{r['design']}` | {r['mode']} | {r['gate_count']} | {r['area_um2']:.3f} | "
        f"{r['delay_ps']:.1f} | {r['slack_ps']:.1f} | {r['leakage_uw']:.4f} | "
        f"{r['dynamic_uw']:.4f} | {r['total_power_uw']:.4f} | {r['pdp_fj']:.4f} | "
        f"{r['edp_fj_ns']:.4f} | {da:+.2f}% | {dd:+.2f}% | {dp:+.2f}% |"
    )

md_path = RES_DIR / "synthesis_comparison.md"
md_path.write_text("\n".join(md_lines) + "\n")
print("\n".join(md_lines))
