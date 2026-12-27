create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty
# Slow, human-speed signals: inputs are synchronised inside the design
set_false_path -from [get_ports {rst_btn_n clr_btn_n col_n[*]}]
set_false_path -to   [get_ports {row_n[*] seg[*] dp dig_n[*] cpu_waiting cpu_fault}]
