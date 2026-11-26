# ============================================================================
# Cadence Genus 21.1 Common-UI Synthesis Script
# Target: gsclib090 (typical.lib, 1.0V, 25C)
# Runs both:
#   1) preserved-architecture mode (avoid ADDF*/ADDH* macros; keep FA/HA/MUX hierarchy)
#   2) unconstrained optimal mode (full flattening + ADDF*/ADDH* allowed)
# ============================================================================

set LIB_PATH "/home/install/FOUNDRY/digital/90nm/dig/lib/typical.lib"
set RTL_DIR  "/home/vlsi20/wallace4x4_project/rtl"
set OUT_DIR  "/home/vlsi20/wallace4x4_project/synthesis/out"
set RPT_DIR  "/home/vlsi20/wallace4x4_project/synthesis/reports"
set SDC_FILE "/home/vlsi20/wallace4x4_project/synthesis/constraints.sdc"

file mkdir $OUT_DIR
file mkdir $RPT_DIR

set RTL_FILES [list \
    "$RTL_DIR/half_adder.v" \
    "$RTL_DIR/full_adder_conv.v" \
    "$RTL_DIR/full_adder_mux.v" \
    "$RTL_DIR/wallace4x4_conv.v" \
    "$RTL_DIR/wallace4x4_mux.v" \
    "$RTL_DIR/wallace4x4_dadda.v" \
]

# Read technology library once per Genus session
read_libs $LIB_PATH

proc synth_one {top_mod mode} {
    global RTL_FILES OUT_DIR RPT_DIR SDC_FILE

    # Clean previous design object if present
    if {[llength [get_db designs *]] > 0} {
        delete_obj [get_db designs *]
    }

    read_hdl -language v2001 $RTL_FILES
    elaborate $top_mod
    read_sdc $SDC_FILE

    if {$mode eq "preserved"} {
        # Disallow dedicated ADDF/ADDH macro cells so gate vs MUX-FA topology is preserved
        set_db [get_db lib_cells */ADDF*] .avoid true
        set_db [get_db lib_cells */ADDH*] .avoid true
        # Keep FA, HA, and mux2_1 module boundaries intact
        foreach mname {full_adder_conv full_adder_mux half_adder mux2_1} {
            set mods [get_db modules *$mname*]
            if {[llength $mods] > 0} {
                set_db $mods .ungroup_ok false
                set_db $mods .boundary_opto false
            }
        }
    } else {
        set_db [get_db lib_cells */ADDF*] .avoid false
        set_db [get_db lib_cells */ADDH*] .avoid false
    }

    set_db syn_generic_effort medium
    set_db syn_map_effort medium
    set_db syn_opt_effort medium

    syn_generic
    syn_map
    syn_opt

    set tag "${top_mod}_${mode}"
    write_hdl > "$OUT_DIR/${tag}_netlist.v"
    write_sdc > "$OUT_DIR/${tag}.sdc"
    write_sdf -timescale ns -nonegchecks > "$OUT_DIR/${tag}.sdf"

    report_area   > "$RPT_DIR/${tag}_area.rpt"
    report_power  > "$RPT_DIR/${tag}_power.rpt"
    report_timing > "$RPT_DIR/${tag}_timing.rpt"
    report_gates  > "$RPT_DIR/${tag}_gates.rpt"
}

foreach top {wallace4x4_conv wallace4x4_mux wallace4x4_dadda} {
    synth_one $top "preserved"
    synth_one $top "unconstrained"
}

puts "GENUS_SYNTHESIS_ALL_DONE"
exit
