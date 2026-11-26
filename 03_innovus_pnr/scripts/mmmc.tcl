# ==============================================================================
# MMMC View Definition for wallace4x4_mux (gsclib090 / gpdk090)
# Verified PDK paths:
#   Libs     : /home/install/FOUNDRY/digital/90nm/dig/lib/{typical,slow,fast}.lib
#   QRC Tech : /home/install/FOUNDRY/digital/90nm/dig/qx/gpdk090_9l.tch
#   CapTbl   : /home/install/FOUNDRY/digital/90nm/dig/captable/gpdk090.lef.extended.CapTbl
#   SDC      : /home/vlsi20/wallace4x4_project/synthesis/out/wallace4x4_mux_preserved.sdc
# ==============================================================================

create_library_set -name libs_typ \
    -timing [list /home/install/FOUNDRY/digital/90nm/dig/lib/typical.lib]
create_library_set -name libs_slow \
    -timing [list /home/install/FOUNDRY/digital/90nm/dig/lib/slow.lib]
create_library_set -name libs_fast \
    -timing [list /home/install/FOUNDRY/digital/90nm/dig/lib/fast.lib]

create_rc_corner -name rc_typ \
    -cap_table /home/install/FOUNDRY/digital/90nm/dig/captable/gpdk090.lef.extended.CapTbl \
    -qx_tech_file /home/install/FOUNDRY/digital/90nm/dig/qx/gpdk090_9l.tch \
    -T 25
create_rc_corner -name rc_slow \
    -cap_table /home/install/FOUNDRY/digital/90nm/dig/captable/gpdk090.lef.extended.CapTbl \
    -qx_tech_file /home/install/FOUNDRY/digital/90nm/dig/qx/gpdk090_9l.tch \
    -T 125
create_rc_corner -name rc_fast \
    -cap_table /home/install/FOUNDRY/digital/90nm/dig/captable/gpdk090.lef.extended.CapTbl \
    -qx_tech_file /home/install/FOUNDRY/digital/90nm/dig/qx/gpdk090_9l.tch \
    -T 0

create_delay_corner -name dc_typ  -library_set libs_typ  -rc_corner rc_typ
create_delay_corner -name dc_slow -library_set libs_slow -rc_corner rc_slow
create_delay_corner -name dc_fast -library_set libs_fast -rc_corner rc_fast

create_constraint_mode -name cm_func \
    -sdc_files [list /home/vlsi20/wallace4x4_project/synthesis/out/wallace4x4_mux_preserved.sdc]

create_analysis_view -name av_typ  -constraint_mode cm_func -delay_corner dc_typ
create_analysis_view -name av_slow -constraint_mode cm_func -delay_corner dc_slow
create_analysis_view -name av_fast -constraint_mode cm_func -delay_corner dc_fast

set_analysis_view -setup [list av_slow av_typ] -hold [list av_fast av_typ]
