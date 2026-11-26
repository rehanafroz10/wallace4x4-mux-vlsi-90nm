# Export signoff GDS (with gpdk090 layer map & merged gsclib090 stdcell GDS)
# plus reusable LEF & Liberty (.lib) IP deliverables for wallace4x4_mux.

set base_dir "/home/vlsi20/wallace4x4_project/innovus"
set ip_dir   "/home/vlsi20/wallace4x4_project/ip_release/wallace4x4_ip"
set gds_dir  "/home/install/FOUNDRY/digital/90nm/dig/gds"
set map_file "/home/install/FOUNDRY/analog/90nm/soce/soce_gds.map"

file mkdir "$ip_dir"
file mkdir "$base_dir/out"

restoreDesign "$base_dir/checkpoints/05_final.enc.dat" wallace4x4_mux

# Add explicit Metal5 PG pins on the top power rings so GDS & LEF have named VDD/VSS pins
createPGPin VDD -net VDD -geom Metal5 10.0 25.25 12.0 26.05
createPGPin VSS -net VSS -geom Metal5 10.0 26.45 12.0 27.25

set merge_cells [list \
    "$gds_dir/AND2X1.gds" \
    "$gds_dir/AND2XL.gds" \
    "$gds_dir/AOI2BB1X1.gds" \
    "$gds_dir/CLKXOR2X1.gds" \
    "$gds_dir/INVXL.gds" \
    "$gds_dir/MX2X1.gds" \
    "$gds_dir/XOR2XL.gds" \
    "$gds_dir/FILL1.gds" \
    "$gds_dir/FILL2.gds" \
    "$gds_dir/FILL4.gds" \
    "$gds_dir/FILL8.gds" \
]

streamOut "$ip_dir/wallace4x4_mux_signoff.gds" \
    -mapFile "$map_file" \
    -merge $merge_cells \
    -units 2000 \
    -mode ALL

# Also copy to innovus/out for consistency
file copy -force "$ip_dir/wallace4x4_mux_signoff.gds" "$base_dir/out/wallace4x4_mux_signoff.gds"

# Export LEF abstract macro for hierarchical 8x8 PnR reuse
write_lef_abstract "$ip_dir/wallace4x4_mux.lef" -stripePin -PGpinLayers {Metal4 Metal5}

# Extract Liberty (.lib) timing model for hierarchical synthesis/STA reuse
do_extract_model "$ip_dir/wallace4x4_mux.lib" -view av_typ

puts "\[DONE\] Exported signoff GDS, LEF macro, and Liberty .lib to $ip_dir"
exit
