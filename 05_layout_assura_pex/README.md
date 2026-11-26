# 05. Custom GPDK090 Layout, Assura GDS Verification & Quantus PEX

- `skill/`: SKILL layout generators for `inv` (`2.0 × 2.8 µm²`) and 20T `fa_tg` (`22.10 × 7.76 µm² = 171.5 µm²`, unified Nwell, distributed PTAP/NTAP latch-up guard pairs, M1/M2 routing).
- `scripts/`: `run_drc_lvs.sh` (OA Assura), `run_assura_gds_verify.sh` & `run_wallace4x4_mux_gds_lvs.py` (direct binary GDS2 DRC/LVS), and `run_postlayout_sim.py` (Quantus 22.1 PEX + post-layout Spectre).
- `gds/`: Custom GDS2 files (`inv.gds`, `fa_tg.gds`) authored from GPDK090 geometry.
- `results/`: Direct Assura GDS verification matrix (`0` DRC errors, `Schematic and Layout Match` on `inv.gds`, `fa_tg.gds`, and `wallace4x4_mux_signoff.gds`) + Quantus PEX results (`164R, 656C` in `fa_tg`, `13/13 PASS`).

![fa_tg Layout](../images/05_virtuoso_layouts/02_lay_fa_tg.png)
![Post-PEX Waveforms](../images/06_simulation_and_signoff/04_postlayout_pex_waveform.png)
