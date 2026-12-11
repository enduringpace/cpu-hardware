# E-Elements EGO1 EES-328-V2.1, XC7A35T-1CSG324C.
# Clock and GPIO assignments follow EGO1 User Manual 2018.04 v2.1.
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33} [get_ports clk_100mhz]
create_clock -name clk_100mhz -period 10.000 [get_ports clk_100mhz]

# S6 RESET# has a board pull-up. Only the reset synchronizer uses this pin.
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports reset_n]
set_false_path -from [get_ports reset_n]

# These are D1 through D4 on the PCB silkscreen, ordered from SW0 to SW3.
set_property -dict {PACKAGE_PIN F6 IOSTANDARD LVCMOS33} [get_ports led_run]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS33} [get_ports led_pass]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS33} [get_ports led_fail]
set_property -dict {PACKAGE_PIN J4 IOSTANDARD LVCMOS33} [get_ports led_timeout]
set_false_path -to [get_ports {led_run led_pass led_fail led_timeout}]

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
