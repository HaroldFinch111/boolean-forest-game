# Run with WSL Vivado 2025.2.1 from scripts/vivado.sh.
set root [file normalize [file join [file dirname [info script]] ..]]
# Detect edits during a build so the delivered bitstream matches the source.
set checked_sources [concat [glob [file join $root rtl *.v]] [file join $root rtl level2_map.vh] \
    [glob [file join $root constraints *.xdc]] \
    [glob [file join $root ip hdmi_tx_1.0 hdl *.v]]]
set initial_source_hashes [exec sha256sum {*}$checked_sources]
set_param general.maxThreads 2
if {[llength [get_projects -quiet]]} {close_project}
open_project [file join $root game andigan.xpr]
set sprite [file join $root rtl player_sprite.v]
if {![llength [get_files -quiet $sprite]]} {add_files -norecurse $sprite}
if {![llength [get_files -quiet -of_objects [get_filesets sim_1] $sprite]]} {
    add_files -fileset sim_1 -norecurse $sprite
}
set_property top boolean_top [get_filesets sources_1]
set_property top_auto_set false [get_filesets sources_1]
set_property AUTO_INCREMENTAL_CHECKPOINT 0 [get_runs synth_1]
set_property INCREMENTAL_CHECKPOINT {} [get_runs synth_1]
set stale [get_files -quiet -of_objects [get_filesets utils_1]]
if {[llength $stale]} {remove_files $stale}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
reset_run synth_1
launch_runs synth_1 -jobs 1
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    error "Synthesis failed: [get_property STATUS [get_runs synth_1]]"
}
launch_runs impl_1 -to_step write_bitstream -jobs 1
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%" ||
    ![string match {*write_bitstream Complete*} [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation failed: [get_property STATUS [get_runs impl_1]]"
}
open_run impl_1
set out [file join $root outputs bitstream_fix]
file mkdir $out
report_drc -file [file join $out drc.rpt] -force
report_methodology -file [file join $out methodology.rpt] -force
report_timing_summary -file [file join $out timing.rpt]
report_io -file [file join $out io.rpt]
set violations [get_drc_violations -quiet]
if {[llength $violations] != 0} {error "DRC violations remain: $violations"}
foreach delay_type {max min} {
    set path [get_timing_paths -delay_type $delay_type -max_paths 1]
    if {[llength $path] == 0} {error "No $delay_type timing path found"}
    if {[get_property SLACK $path] < 0} {error "$delay_type timing failed"}
}
set bit [file join $root game andigan.runs impl_1 boolean_top.bit]
if {![file exists $bit] || [file size $bit] == 0} {error "No bitstream produced"}
if {[exec sha256sum {*}$checked_sources] ne $initial_source_hashes} {
    error {Sources changed during build. Rebuild the current source before delivery.}
}
set hash_file [open [file join $out build_sources.sha256] w]
puts $hash_file [string map [list "$root/" ""] $initial_source_hashes]
close $hash_file
file copy -force $bit [file join $out boolean_top.bit]
puts "BITSTREAM_FIX_PASS [version -short] [file size $bit] bytes"
close_project

source [file join $root scripts register_simsets.tcl]
