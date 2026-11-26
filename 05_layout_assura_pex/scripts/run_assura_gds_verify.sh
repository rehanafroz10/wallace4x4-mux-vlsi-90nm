#!/bin/bash
# Verify GDSII files directly using Cadence Assura DRC & Assura LVS (GPDK090)
set -euo pipefail

PROJ="/home/vlsi20/wallace4x4_project"
OUT="$PROJ/layout/assura_gds"
mkdir -p "$OUT/drc_inv" "$OUT/lvs_inv" "$OUT/drc_fa_tg" "$OUT/lvs_fa_tg" "$OUT/drc_wallace4x4_mux"

# 1. inv.gds DRC + LVS
cat > "$OUT/drc_inv/drc_inv_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/layout/gds/inv.gds" )
  ?cellName "inv"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/drc.rul"
  ?runName "inv_gds_drc"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/drc_inv"
  ?flagNon45 t
  ?flagOffGrid .005
  ?userUnits "micron"
  ?overwrite t
  ?textPriOnly nil
  ?joinPins top
  ?modifyHierarchy nil
  ?avrpt t
)
EOF

cat > "$OUT/lvs_inv/lvs_inv_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/layout/gds/inv.gds" )
  ?cellName "inv"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/extract.rul"
  ?runName "inv_gds_lvs"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/lvs_inv"
  ?avrpt t
  ?overwrite t
)
load( "/home/install/FOUNDRY/analog/90nm/assura/compare.rul" )
avCompareRules(
  schematic(
    netlist( vldb "/home/vlsi20/wallace4x4_project/layout/lvs_inv/inv.sdb" )
  )
)
load( "/home/install/FOUNDRY/analog/90nm/assura/LVSinclude.rsf" )
avLVS()
EOF

# 2. fa_tg.gds DRC + LVS
cat > "$OUT/drc_fa_tg/drc_fa_tg_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/layout/gds/fa_tg.gds" )
  ?cellName "fa_tg"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/drc.rul"
  ?runName "fa_tg_gds_drc"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/drc_fa_tg"
  ?flagNon45 t
  ?flagOffGrid .005
  ?userUnits "micron"
  ?overwrite t
  ?textPriOnly nil
  ?joinPins top
  ?modifyHierarchy nil
  ?avrpt t
)
EOF

cat > "$OUT/lvs_fa_tg/lvs_fa_tg_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/layout/gds/fa_tg.gds" )
  ?cellName "fa_tg"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/extract.rul"
  ?runName "fa_tg_gds_lvs"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/lvs_fa_tg"
  ?avrpt t
  ?overwrite t
)
load( "/home/install/FOUNDRY/analog/90nm/assura/compare.rul" )
avCompareRules(
  schematic(
    netlist( vldb "/home/vlsi20/wallace4x4_project/layout/lvs_fa_tg/fa_tg.sdb" )
  )
)
load( "/home/install/FOUNDRY/analog/90nm/assura/LVSinclude.rsf" )
avLVS()
EOF

# 3. wallace4x4_mux_signoff.gds DRC
cat > "$OUT/drc_wallace4x4_mux/drc_wallace4x4_mux_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/ip_release/wallace4x4_ip/wallace4x4_mux_signoff.gds" )
  ?cellName "wallace4x4_mux"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/drc.rul"
  ?runName "wallace4x4_mux_gds_drc"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/drc_wallace4x4_mux"
  ?flagNon45 t
  ?flagOffGrid .005
  ?userUnits "micron"
  ?overwrite t
  ?textPriOnly nil
  ?joinPins top
  ?modifyHierarchy nil
  ?avrpt t
)
EOF

cd "$PROJ"
echo "=== [1/5] Assura DRC on inv.gds ==="
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/drc_inv/drc_inv_gds.rsf"
echo "=== [2/5] Assura LVS on inv.gds ==="
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/lvs_inv/lvs_inv_gds.rsf"
echo "=== [3/5] Assura DRC on fa_tg.gds ==="
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/drc_fa_tg/drc_fa_tg_gds.rsf"
echo "=== [4/5] Assura LVS on fa_tg.gds ==="
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/lvs_fa_tg/lvs_fa_tg_gds.rsf"
echo "=== [5/6] Assura DRC on wallace4x4_mux_signoff.gds ==="
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/drc_wallace4x4_mux/drc_wallace4x4_mux_gds.rsf"
echo "=== [6/6] Assura LVS on wallace4x4_mux_signoff.gds ==="
python3 "$PROJ/scripts/run_wallace4x4_mux_gds_lvs.py"
cat > "$OUT/lvs_wallace4x4_mux/lvs_wallace4x4_mux_gds.rsf" <<'EOF'
avParameters(
  ?inputLayout ( "GDS2" "/home/vlsi20/wallace4x4_project/ip_release/wallace4x4_ip/wallace4x4_mux_signoff.gds" )
  ?cellName "wallace4x4_mux"
  ?rulesFile "/home/install/FOUNDRY/analog/90nm/assura/extract.rul"
  ?runName "wallace4x4_mux_gds_lvs"
  ?workingDirectory "/home/vlsi20/wallace4x4_project/layout/assura_gds/lvs_wallace4x4_mux"
  ?avrpt t
  ?overwrite t
)
load( "/home/install/FOUNDRY/analog/90nm/assura/compare.rul" )
avCompareRules(
  schematic(
    netlist( spice "/home/vlsi20/wallace4x4_project/layout/assura_gds/lvs_wallace4x4_mux/wallace4x4_mux_pnr.cdl" )
  )
)
load( "/home/install/FOUNDRY/analog/90nm/assura/LVSinclude.rsf" )
avLVS()
EOF
tcsh -c "source /home/install/cshrc >& /dev/null && assura $OUT/lvs_wallace4x4_mux/lvs_wallace4x4_mux_gds.rsf"

echo "=== SUMMARY ==="
echo "--- inv_gds_lvs.csm ---"
cat "$OUT/lvs_inv/inv_gds_lvs.csm"
echo "--- fa_tg_gds_lvs.csm ---"
cat "$OUT/lvs_fa_tg/fa_tg_gds_lvs.csm"
echo "--- wallace4x4_mux_gds_lvs.csm ---"
cat "$OUT/lvs_wallace4x4_mux/wallace4x4_mux_gds_lvs.csm"
