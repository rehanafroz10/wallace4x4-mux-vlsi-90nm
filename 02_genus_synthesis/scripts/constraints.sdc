# ============================================================================
# SDC Constraints for 4x4 Multipliers (gsclib090 typical.lib, 1ns / 1pF units)
# ============================================================================

# Virtual clock: 5.0 ns period (200 MHz)
create_clock -name vclk -period 5.0 -waveform {0.0 2.5}

# Input / Output timing budget against virtual clock
set_input_delay  0.50 -clock vclk [all_inputs]
set_output_delay 0.50 -clock vclk [all_outputs]

# Realistic input transition and output capacitive load (gsclib090)
set_input_transition 0.10 [all_inputs]
set_load 0.02 [all_outputs]
