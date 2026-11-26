# ####################################################################

#  Created by Genus(TM) Synthesis Solution 21.14-s082_1 on Thu Nov 26 16:12:10 IST 2026

# ####################################################################

set sdc_version 2.0

set_units -capacitance 1000fF
set_units -time 1000ps

# Set the current design
current_design wallace4x4_dadda

create_clock -name "vclk" -period 5.0 -waveform {0.0 2.5} 
set_load -pin_load 0.02 [get_ports {P[7]}]
set_load -pin_load 0.02 [get_ports {P[6]}]
set_load -pin_load 0.02 [get_ports {P[5]}]
set_load -pin_load 0.02 [get_ports {P[4]}]
set_load -pin_load 0.02 [get_ports {P[3]}]
set_load -pin_load 0.02 [get_ports {P[2]}]
set_load -pin_load 0.02 [get_ports {P[1]}]
set_load -pin_load 0.02 [get_ports {P[0]}]
set_clock_gating_check -setup 0.0 
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {A[3]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {A[2]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {A[1]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {A[0]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {B[3]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {B[2]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {B[1]}]
set_input_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {B[0]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[7]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[6]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[5]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[4]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[3]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[2]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[1]}]
set_output_delay -clock [get_clocks vclk] -add_delay 0.5 [get_ports {P[0]}]
set_input_transition 0.1 [get_ports {A[3]}]
set_input_transition 0.1 [get_ports {A[2]}]
set_input_transition 0.1 [get_ports {A[1]}]
set_input_transition 0.1 [get_ports {A[0]}]
set_input_transition 0.1 [get_ports {B[3]}]
set_input_transition 0.1 [get_ports {B[2]}]
set_input_transition 0.1 [get_ports {B[1]}]
set_input_transition 0.1 [get_ports {B[0]}]
set_wire_load_mode "enclosed"
set_dont_use false [get_lib_cells typical/ADDFHX1]
set_dont_use false [get_lib_cells typical/ADDFHX2]
set_dont_use false [get_lib_cells typical/ADDFHX4]
set_dont_use false [get_lib_cells typical/ADDFHXL]
set_dont_use false [get_lib_cells typical/ADDFX1]
set_dont_use false [get_lib_cells typical/ADDFX2]
set_dont_use false [get_lib_cells typical/ADDFX4]
set_dont_use false [get_lib_cells typical/ADDFXL]
set_dont_use false [get_lib_cells typical/ADDHX1]
set_dont_use false [get_lib_cells typical/ADDHX2]
set_dont_use false [get_lib_cells typical/ADDHX4]
set_dont_use false [get_lib_cells typical/ADDHXL]
