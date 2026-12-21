set root [file normalize [file join [file dirname [info script]] ..]]
create_project andigan [file join $root game] -part xc7s50csga324-1
foreach module {boolean_top controls video_timing game player_phys map_rom render player_sprite level2 level2_view} {
    add_files [file join $root rtl $module.v]
}
add_files [file join $root rtl level2_map.vh]
add_files [glob [file join $root ip hdmi_tx_1.0 hdl *.v]]
add_files -fileset constrs_1 [file join $root constraints boolean.xdc]
set_property top boolean_top [get_filesets sources_1]
set_property top_auto_set false [get_filesets sources_1]
set_property AUTO_INCREMENTAL_CHECKPOINT 0 [get_runs synth_1]
add_files -fileset sim_1 [file join $root sim tb_game.sv]
add_files -fileset sim_1 [file join $root rtl player_sprite.v]
set_property top tb_game [get_filesets sim_1]
set_property top_auto_set false [get_filesets sim_1]
set_property xsim.simulate.runtime all [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "top=[get_property TOP [get_filesets sim_1]]"
close_project


source [file join $root scripts register_simsets.tcl]
