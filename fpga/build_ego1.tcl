if {$argc != 1 || [lindex $argv 0] ni {5 46}} {
    error "Usage: vivado -mode batch -source build_ego1.tcl -tclargs 5|46"
}

set isa_level [lindex $argv 0]
set fpga_dir [file dirname [file normalize [info script]]]
set rtl_dir [file join [file dirname $fpga_dir] rtl]
set part xc7a35tcsg324-1

# The board top reads these literal paths from the current build directory.
foreach image {imem.hex dmem.hex} {
    if {![file isfile $image]} {
        error "Missing memory image: [file normalize $image]"
    }
}

read_verilog [lsort [glob -directory $rtl_dir *.v]]
read_verilog [file join $fpga_dir ego1_top.v]
read_xdc [file join $fpga_dir ego1.xdc]

synth_design -top ego1_top -part $part -include_dirs [list $rtl_dir] \
    -generic [list ISA_LEVEL=$isa_level]
opt_design
place_design
phys_opt_design
route_design
set worst_setup [get_timing_paths -delay_type max -max_paths 1 -nworst 1]
if {[llength $worst_setup] == 1 && [get_property SLACK $worst_setup] < 0} {
    phys_opt_design -directive Explore
}

report_utilization -file utilization.rpt
report_timing_summary -delay_type min_max -report_unconstrained \
    -check_timing_verbose -file timing_summary.rpt
report_drc -file drc.rpt
write_checkpoint -force ego1_routed.dcp

foreach {check delay_type} {Setup max Hold min} {
    set path [get_timing_paths -delay_type $delay_type -max_paths 1 -nworst 1]
    if {[llength $path] != 1} {
        error "No constrained $check timing path found"
    }
    set slack [get_property SLACK $path]
    puts "$check worst slack: $slack ns"
    if {$slack < 0} {
        error "$check timing failed. See timing_summary.rpt."
    }
}

write_bitstream -force ego1_la32_${isa_level}.bit
