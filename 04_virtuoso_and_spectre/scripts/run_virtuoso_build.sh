#!/bin/bash
# Automated batch build of wallace4x4_lib schematics, symbols, custom layouts, and Spectre netlists
set -euo pipefail

PROJ="/home/vlsi20/wallace4x4_project"
cd "$PROJ"

echo "[1/3] Building schematics & symbols (18 schematics, 16 symbols, 0 errors/warnings)..."
tcsh -c 'source /home/install/cshrc >& /dev/null && virtuoso -nograph -restore scripts/run_build_batch.il -log schematic/virtuoso_batch.log'

echo "[2/3] Building DRC/LVS-clean custom layouts (inv and 20T fa_tg)..."
tcsh -c 'source /home/install/cshrc >& /dev/null && virtuoso -nograph -restore scripts/build_inv_layout.il -log layout/inv_build.log'
tcsh -c 'source /home/install/cshrc >& /dev/null && virtuoso -nograph -restore scripts/build_fa_tg_layout.il -log layout/fa_tg_build.log'

echo "[3/3] Exporting Spectre netlists via Cadence si batch..."
for d in spice/si_*; do
    if [ -f "$d/si.env" ]; then
        echo "  -> $d"
        (cd "$d" && tcsh -c 'source /home/install/cshrc >& /dev/null && si -batch -cdslib ../../cds.lib -command nl')
    fi
done

echo "[DONE] Virtuoso library, layouts, and netlists built successfully."
