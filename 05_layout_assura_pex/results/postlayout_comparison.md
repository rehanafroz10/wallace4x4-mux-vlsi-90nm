# Pre-Layout vs Post-Layout Quantus RC PEX Comparison (GPDK090 NN, 1.2V, 27°C)

Extraction tool: **Cadence Assura 4.1 DRC/LVS + Quantus 22.1 RC-coupled (`qrcTechFile`, VSS ground)**  
Load capacitance: **10 fF** per output

| Cell | Stage | Parasitics | Vectors | Worst Delay (ps) | Avg Power (µW) | Leakage (nW) | PDP (fJ) |
|---|---|---|---|---:|---:|---:|---:|
| `inv` | Pre-layout (Schematic) | 0R, 0C | 4/4 | 44.7 | 1.3361 | 64.2539 | 0.0597 |
| `inv` | Post-layout (Quantus PEX) | 14R, 44C | 4/4 | 45.77 | 1.3567 | 64.2528 | 0.0621 |
| `fa_tg` | Pre-layout (Schematic) | 0R, 0C | 13/13 | 100.79 | 1.894 | 390.0255 | 0.1909 |
| `fa_tg` | Post-layout (Quantus PEX) | 164R, 656C | 13/13 | 179.42 | 3.3234 | 390.0148 | 0.5963 |

### Post-Layout Parasitic Impact on `fa_tg`
- Delay (`SUM` max: 100.79 ps -> 179.42 ps; `COUT` max: 78.94 ps -> 140.48 ps): **+78.01%**
- Average Power: **+75.47%**
- Power-Delay Product (PDP): **+212.36%**
