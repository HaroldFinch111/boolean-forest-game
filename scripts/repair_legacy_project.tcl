# Align the legacy entry with the verified board-level project, retaining its ID.
# Close other Vivado windows using either project before running this script.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength [get_projects -quiet]]} {close_project}
set canonical [file join $root game andigan.xpr]
set legacy [file join $root vivado andigan.xpr]
set backup [file join $root outputs bitstream_fix legacy_before_repair.xpr]
file mkdir [file dirname $backup]
if {![file exists $backup]} {file copy $legacy $backup}
set handle [open $legacy r]
set old_xml [read $handle]
close $handle
set handle [open $canonical r]
set xml [read $handle]
close $handle
set old_id [regexp -inline {<Option Name="Id" Val="[^"]+"} $old_xml]
set new_id [regexp -inline {<Option Name="Id" Val="[^"]+"} $xml]
if {[llength $old_id] && [llength $new_id]} {
    set xml [string map [list [lindex $new_id 0] [lindex $old_id 0]] $xml]
}
set xml [string map [list $canonical $legacy] $xml]
set handle [open $legacy w]
puts -nonewline $handle $xml
close $handle
open_project $legacy
if {[get_property TOP [get_filesets sources_1]] ne "boolean_top"} {error "Wrong design top"}
if {[get_property TOP [get_filesets sim_1]] ne "tb_game"} {error "Wrong simulation top"}
if {![llength [get_files -quiet */boolean.xdc]]} {error "Board constraints missing"}
puts "LEGACY_CONFIG_PASS [get_property TOP [get_filesets sources_1]]"
close_project
