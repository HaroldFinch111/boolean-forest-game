set root [file normalize [file join [file dirname [info script]] ..]]
open_project [file join $root game andigan.xpr]
foreach {simset top} {sim_resize tb_resize sim_visual tb_visual sim_controls tb_controls sim_feel tb_feel sim_level2 tb_level2} {
    if {![llength [get_filesets -quiet $simset]]} {create_fileset -simset $simset}
    set file [file join $root sim ${top}.sv]
    if {![llength [get_files -quiet -of_objects [get_filesets $simset] $file]]} {
        add_files -fileset $simset -norecurse $file
    }
    set_property top $top [get_filesets $simset]
    set_property top_auto_set false [get_filesets $simset]
    set_property SOURCE_SET sources_1 [get_filesets $simset]
    set_property xsim.simulate.runtime all [get_filesets $simset]
    update_compile_order -fileset $simset
}
current_fileset -simset [get_filesets sim_1]
close_project
puts {EXTRA_SIMSETS_REGISTERED}
