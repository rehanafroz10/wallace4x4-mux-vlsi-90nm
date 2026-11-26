#!/bin/bash
# Complete Innovus PnR runner for wallace4x4_mux (gsclib090 / gpdk090)
# Usage:
#   bash run_innovus.sh batch   -> runs innovus -no_gui -file innovus_run.tcl
#   bash run_innovus.sh gui     -> launches Xvfb virtual display & runs innovus to capture all stage PNG/GIF screenshots
set -euo pipefail

DIR="/home/vlsi20/wallace4x4_project/innovus"
MODE="${1:-all}"
cd "$DIR"

if [ "$MODE" = "batch" ] || [ "$MODE" = "all" ]; then
    echo "[1/2] Running Innovus in batch mode (-no_gui)..."
    tcsh -c "source /home/install/cshrc >& /dev/null && cd $DIR && innovus -no_gui -file innovus_run.tcl -log reports/innovus_batch.log"
fi

if [ "$MODE" = "gui" ] || [ "$MODE" = "all" ]; then
    echo "[2/2] Capturing real Innovus GUI screenshots via Xvfb into $DIR/images/..."
    Xvfb :78 -screen 0 1600x1200x24 >/dev/null 2>&1 &
    XVFBPID=$!
    trap "kill $XVFBPID 2>/dev/null || true" EXIT
    sleep 2
    tcsh -c "source /home/install/cshrc >& /dev/null && setenv DISPLAY :78 && cd $DIR && innovus -file innovus_run.tcl -log reports/innovus_gui.log"
    kill $XVFBPID 2>/dev/null || true
fi

echo "=== Reports & Outputs ==="
ls -lh "$DIR/reports" "$DIR/out" "$DIR/images" "$DIR/checkpoints"
