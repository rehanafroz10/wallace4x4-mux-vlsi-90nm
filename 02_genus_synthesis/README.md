# 02. Cadence Genus 21.14 ASIC Synthesis (`GSCLIB090`)

- `scripts/`: `run_genus.tcl`, `constraints.sdc` (`4.0 ns` virtual combinational timing constraint, `1.0V typical.lib`), and `parse_genus_reports.py`.
- `netlists/`: Mapped Verilog netlists and SDC constraints for `conv`, `mux`, and `dadda` in both `preserved` and `unconstrained` synthesis modes.
- `reports/`: Genus `area`, `gates`, `power`, and `timing` reports + `synthesis_comparison.{csv,md}`.

![Genus Comparison](../images/02_genus_synthesis/01_genus_synthesis_comparison.png)
![Genus Gate Breakdown](../images/02_genus_synthesis/02_genus_gate_breakdown.png)
