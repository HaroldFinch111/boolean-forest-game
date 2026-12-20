set root [file normalize [file join [file dirname [info script]] ..]]
open_project [file join $root vivado andigan.xpr]
set_param general.maxThreads 2
launch_runs synth_1 -jobs 1
wait_on_run synth_1
puts "SYNTH_STATUS=[get_property STATUS [get_runs synth_1]]"
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Synthesis failed"}
launch_runs impl_1 -to_step write_bitstream -jobs 1
wait_on_run impl_1
puts "IMPL_STATUS=[get_property STATUS [get_runs impl_1]]"
if {![string match {*write_bitstream Complete*} [get_property STATUS [get_runs impl_1]]]} {error "Bitstream generation failed"}
set bit [file join $root vivado andigan.runs impl_1 boolean_top.bit]
if {![file exists $bit] || [file size $bit] == 0} {error "No bitstream produced"}
puts "LEGACY_BITSTREAM_PASS [file size $bit] bytes"
close_project
