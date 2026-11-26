# 03. Cadence Innovus 21.15 Physical Implementation (PnR & Signoff Macro)

- `scripts/`: `innovus_run.tcl` (Floorplan, `M5/M4` core ring + `M4` stripes + `sroute`, placement, NanoRoute, filler insertion, OCV signoff analysis), `export_signoff_ip.tcl` (`Metal5` `VDD`/`VSS` PG pins + merged stdcell/filler GDS, LEF, Liberty `.lib` export), `mmmc.tcl`, `run_innovus.sh`.
- `reports/`: Post-route signoff `area.rpt`, `connectivity.rpt` (`0` errors), `drc.rpt` (`0` violations), `power.rpt`, `timing.rpt` (`+1.358 ns` slack MET), and `summary.rpt`.

| Floorplan | Power Grid | Routed Layout | Chip Die View |
| :---: | :---: | :---: | :---: |
| ![FP](../images/03_innovus_pnr/01_floorplan.png) | ![PG](../images/03_innovus_pnr/02_power_grid.png) | ![Route](../images/03_innovus_pnr/04_routed_layout.png) | ![Die](../images/03_innovus_pnr/05_die_view.png) |
