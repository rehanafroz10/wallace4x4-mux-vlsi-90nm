# Phase 3: Cadence Genus Synthesis Comparison (`gsclib090/typical.lib`, 1.0 V, 25 °C)

Virtual clock period = 5.0 ns, `input_delay` = 0.5 ns, `output_delay` = 0.5 ns, `load` = 20 fF, `input_transition` = 0.1 ns.

## Summary Table (All 6 Runs)

| Design | Mode | Gates | Area (µm²) | Delay (ps) | Slack (ps) | Leakage (µW) | Dynamic (µW) | Total Power (µW) | PDP (fJ) | EDP (fJ·ns) | ΔArea vs Conv | ΔDelay vs Conv | ΔPower vs Conv |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `wallace4x4_conv` | preserved | 64 | 320.926 | 753.0 | 3247.0 | 1.4827 | 28.1648 | 29.6475 | 22.3246 | 16.8104 | +0.00% | +0.00% | +0.00% |
| `wallace4x4_mux` | preserved | 56 | 320.926 | 1093.0 | 2907.0 | 1.9888 | 35.1580 | 37.1468 | 40.6015 | 44.3774 | +0.00% | +45.15% | +25.29% |
| `wallace4x4_dadda` | preserved | 56 | 320.926 | 1093.0 | 2907.0 | 1.9883 | 34.5512 | 36.5396 | 39.9378 | 43.6520 | +0.00% | +45.15% | +23.25% |
| `wallace4x4_conv` | unconstrained | 28 | 278.539 | 870.0 | 3130.0 | 1.2050 | 18.1307 | 19.3356 | 16.8220 | 14.6351 | +0.00% | +0.00% | +0.00% |
| `wallace4x4_mux` | unconstrained | 49 | 284.594 | 1110.0 | 2890.0 | 1.3760 | 26.4981 | 27.8741 | 30.9403 | 34.3437 | +2.17% | +27.59% | +44.16% |
| `wallace4x4_dadda` | unconstrained | 58 | 284.594 | 1179.0 | 2821.0 | 1.3665 | 29.3268 | 30.6934 | 36.1875 | 42.6651 | +2.17% | +35.52% | +58.74% |
