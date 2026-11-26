# 04. Virtuoso Schematics & Spectre 21.1 Characterization (`GPDK090`)

- `skill/`: `build_wallace_lib.il` — SKILL script building all `18` fully Manhattan-wired schematics and `16` symbols (`inv`, `mux2_cmos`, `mux2_tg`, `fa_conv` 42T, `fa_mux` 38T, `fa_tg` 20T, `wallace4x4_conv/mux/dadda/tg`, testbenches) passing `schCheck (0 0)`.
- `scripts/`: `run_spectre_suite.py` and `run_virtuoso_build.sh`.
- `results/`: Standalone FA (`13/13 PASS`), 4×4 multiplier (`256/256 PASS`), and 8 PVT/VDD corner CSVs (`spectre_corners_vdd.csv`) + `spectre_summary.md`.

![Spectre Comparison](../images/06_simulation_and_signoff/03_spectre_mult_comparison.png)
