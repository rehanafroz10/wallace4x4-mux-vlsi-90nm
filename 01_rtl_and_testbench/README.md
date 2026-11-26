# 01. RTL Design & Functional Testbenches

- `rtl/`: Structural Verilog modules (`half_adder.v`, `full_adder_conv.v`, `full_adder_mux.v`, `wallace4x4_conv.v`, `wallace4x4_mux.v`, `wallace4x4_dadda.v`).
- `tb/`: Exhaustive testbenches (`tb_fa_all.v`, `tb_wallace4x4.v`, `tb_wallace4x4_gls.v`, `tb_gls_single.v`).
- `results/`: Cadence Xcelium 22.09 simulation logs (`256/256 PASS, FAIL=0`), 256-vector golden table (`rtl_vectors_256.csv`), and SDF gate-level simulation summary.

![RTL Waveform](../images/06_simulation_and_signoff/01_rtl_waveform.png)
