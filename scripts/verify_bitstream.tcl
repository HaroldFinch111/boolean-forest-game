set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength [get_projects -quiet]]} {close_project}
open_project [file join $root game andigan.xpr]
open_run impl_1
set out [file join $root outputs bitstream_fix]
file mkdir $out
report_drc -file [file join $out drc.rpt] -force
report_methodology -file [file join $out methodology.rpt] -force
report_timing_summary -file [file join $out timing.rpt]
report_io -file [file join $out io.rpt]
if {[llength [get_drc_violations -quiet]]} {error "DRC violations remain"}
foreach delay_type {max min} {
    set path [get_timing_paths -delay_type $delay_type -max_paths 1]
    if {[llength $path] == 0} {error "No $delay_type timing path found"}
    puts "$delay_type SLACK=[get_property SLACK $path]"
    if {[get_property SLACK $path] < 0} {error "$delay_type timing failed"}
}
set bit [file join $root game andigan.runs impl_1 boolean_top.bit]
if {![file exists $bit] || [file size $bit] == 0} {error "Missing bitstream"}
file copy -force $bit [file join $out boolean_top.bit]
puts "BITSTREAM_FIX_PASS [version -short] [file size $bit] bytes"
close_project
