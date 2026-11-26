# ==============================================================================
# Cadence Innovus 21.15 Complete PnR Flow for wallace4x4_mux (gsclib090 / gpdk090)
# Directory: /home/vlsi20/wallace4x4_project/innovus
# Supports both batch (-no_gui) execution and GUI screenshot capture (Xvfb)
# ==============================================================================

set base_dir "/home/vlsi20/wallace4x4_project/innovus"
set syn_dir  "/home/vlsi20/wallace4x4_project/synthesis/out"
set pdk_dig  "/home/install/FOUNDRY/digital/90nm/dig"

file mkdir "$base_dir/checkpoints"
file mkdir "$base_dir/images"
file mkdir "$base_dir/reports"
file mkdir "$base_dir/out"

proc snap_layout {img_name view_mode} {
    global base_dir
    if {[catch {
        setDrawView $view_mode
        fit
        redraw
        gui_dump_picture "$base_dir/images/${img_name}.png" -format PNG -width 1600 -height 1200
        dumpToGIF "$base_dir/images/${img_name}.gif"
        puts "\[SNAP\] Captured $base_dir/images/${img_name}.png and .gif"
    } err]} {
        puts "\[INFO\] Batch/no-GUI mode ($img_name): $err"
    }
}

# ------------------------------------------------------------------------------
# 1. Design Initialization
# ------------------------------------------------------------------------------
set init_gnd_net VSS
set init_pwr_net VDD
set init_verilog  "$syn_dir/wallace4x4_mux_preserved_netlist.v"
set init_top_cell "wallace4x4_mux"
set init_lef_file "$pdk_dig/lef/gsclib090_translated.lef"
set init_mmmc_file "$base_dir/mmmc.tcl"

init_design

# Connect power/ground global nets
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *

# ------------------------------------------------------------------------------
# 2. Floorplan (Aspect ratio 1.0, Core utilization 0.65, Ring margin 3.6 um)
#    Metal layers verified from gsclib090_translated.lef:
#      M1(H), M2(V), M3(H), M4(V), M5(H), M6(V)
# ------------------------------------------------------------------------------
floorPlan -site gsclib090site -r 1.0 0.65 3.6 3.6 3.6 3.6
saveDesign "$base_dir/checkpoints/01_floorplan.enc"
snap_layout "01_floorplan" "fplan"

# ------------------------------------------------------------------------------
# 3. Power Planning: Power Rings (M5 H / M4 V), Vertical Stripes (M4), & sroute
# ------------------------------------------------------------------------------
setAddRingMode -ring_target default -extend_over_row 0 -ignore_rows 0 -avoid_short 0
addRing -nets {VDD VSS} -type core_rings -follow core \
    -layer {top Metal5 bottom Metal5 left Metal4 right Metal4} \
    -width 0.8 -spacing 0.4 -offset 0.6

addStripe -nets {VDD VSS} -layer Metal4 -direction vertical \
    -width 0.4 -spacing 0.4 -set_to_set_distance 9.0 \
    -start_from left -start_offset 4.5 -stop_offset 4.5

sroute -connect { blockPin padPin padRing corePin floatingStripe } \
    -layerChangeRange { Metal1(1) Metal5(5) } \
    -allowJogging 1 -crossoverViaLayerRange { Metal1(1) Metal5(5) } \
    -nets { VDD VSS } -allowLayerChange 1

saveDesign "$base_dir/checkpoints/02_power_grid.enc"
snap_layout "02_power_grid" "fplan"

# ------------------------------------------------------------------------------
# 4. Placement & IO Pin Assignment
# ------------------------------------------------------------------------------
setPlaceMode -fp false
placeDesign
assignIoPins -pin *
saveDesign "$base_dir/checkpoints/03_placed.enc"
snap_layout "03_placement" "place"

# ------------------------------------------------------------------------------
# 5. CTS Check (Combinational Design Notice)
# ------------------------------------------------------------------------------
set reg_list [all_registers]
set num_regs [llength $reg_list]
set fp [open "$base_dir/reports/cts_status.rpt" "w"]
if {$num_regs == 0} {
    puts $fp "Design wallace4x4_mux is purely COMBINATIONAL (0 sequential registers, virtual clock 'vclk')."
    puts $fp "Clock Tree Synthesis (ccopt_design) is NOT applicable without flip-flops."
    puts $fp "To run physical CTS in Innovus: wrap A\[3:0\], B\[3:0\] inputs and P\[7:0\] outputs in posedge clk registers in RTL and constrain create_clock \[get_ports clk\]."
    puts "\[INFO\] Purely combinational design (0 registers, virtual clock vclk) — CTS cleanly bypassed."
} else {
    puts $fp "Sequential registers found: $num_regs. Running ccopt_design."
    ccopt_design
}
close $fp

# ------------------------------------------------------------------------------
# 6. NanoRoute Detailed Routing & Filler Insertion
# ------------------------------------------------------------------------------
routeDesign -globalDetail
saveDesign "$base_dir/checkpoints/04_routed_prefill.enc"
snap_layout "04_routed_layout" "place"

addFiller -cell FILL8 FILL4 FILL2 FILL1 -prefix FILLER -fitGap
saveDesign "$base_dir/checkpoints/05_final.enc"

# Capture Die / Physical View (Metal + Cells + Power Grid fitted across full die)
snap_layout "05_die_view" "place"
snap_layout "06_amoeba_view" "amoeba"

# ------------------------------------------------------------------------------
# 7. Signoff Extraction, Timing, Area, Power, DRC, Connectivity & GDS StreamOut
# ------------------------------------------------------------------------------
setAnalysisMode -analysisType onChipVariation -cppr both
setExtractRCMode -engine postRoute
extractRC

timeDesign -postRoute -outDir "$base_dir/reports"
report_timing -max_paths 5 > "$base_dir/reports/timing.rpt"
report_area                > "$base_dir/reports/area.rpt"
report_power               > "$base_dir/reports/power.rpt"
summaryReport -noHtml -outfile "$base_dir/reports/summary.rpt"

verify_drc -report "$base_dir/reports/drc.rpt"
verifyConnectivity -type all -error 1000 -warning 50 -report "$base_dir/reports/connectivity.rpt"

rcOut -spef "$base_dir/out/wallace4x4_mux.spef"
defOut -floorplan -netlist -routing "$base_dir/out/wallace4x4_mux.def"
saveNetlist "$base_dir/out/wallace4x4_mux_pnr.v"
write_sdf "$base_dir/out/wallace4x4_mux.sdf"
streamOut "$base_dir/out/wallace4x4_mux.gds" -libName DesignLib -units 2000 -mode ALL

puts "\[DONE\] Innovus PnR flow for wallace4x4_mux completed."
exit
