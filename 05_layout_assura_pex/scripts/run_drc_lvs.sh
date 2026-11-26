#!/bin/bash
# Automated Assura DRC, Assura LVS, and Quantus RC PEX runner for wallace4x4_lib cells (inv, fa_tg)
set -euo pipefail

PROJ="/home/vlsi20/wallace4x4_project"
cd "$PROJ"

for CELL in inv fa_tg; do
    echo "============================================================"
    echo "[DRC] Running Assura DRC on wallace4x4_lib/$CELL..."
    tcsh -c "source /home/install/cshrc >& /dev/null && assura layout/drc_${CELL}/drc_${CELL}.rsf"

    echo "[LVS] Generating schematic VLDB and running Assura LVS on wallace4x4_lib/$CELL..."
    tcsh -c "source /home/install/cshrc >& /dev/null && dfIIToVldb layout/lvs_${CELL}/${CELL}.vlr && assura layout/lvs_${CELL}/lvs_${CELL}.rsf"

    echo "[PEX] Running Quantus RC-coupled extraction on wallace4x4_lib/$CELL..."
    (cd "layout/lvs_${CELL}" && tcsh -c "source /home/install/cshrc >& /dev/null && quantus -cmd qrc_${CELL}.ccl")

    echo "--- Summary ($CELL) ---"
    cat "layout/lvs_${CELL}/${CELL}_lvs.csm"
done

echo "[DONE] Assura DRC, Assura LVS, and Quantus PEX completed."
