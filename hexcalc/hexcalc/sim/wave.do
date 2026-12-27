# Questa: full calculator with waveforms:  do wave.do
quit -sim
if {![file exists work]} { vlib work }
vlog -vlog01compat ../rtl/*.v ../tb/*.v
vsim -onfinish stop -voptargs="+acc" -gRANDOM_TESTS=0 work.tb_calc_top
set d sim:/tb_calc_top/dut
add wave -group Keys  $d/row_n $d/col_n -radix hex $d/key_code $d/key_event $d/clr_event
add wave -group IRQ   $d/irq_req $d/irq_is_clr $d/irq_ack $d/irq_ack_clr $d/cpu_waiting
add wave -group Bus   $d/clk -radix hex $d/addr_bus $d/data_bus $d/mem_rd $d/mem_wr $d/cs_rom $d/cs_ram $d/cs_io
add wave -group CPU   -radix unsigned $d/u_cpu/u_ctrl/state -radix hex $d/u_cpu/ir $d/u_cpu/u_dp/pc $d/u_cpu/u_dp/a $d/u_cpu/u_dp/b $d/u_cpu/u_dp/x $d/u_cpu/u_dp/sp -radix binary $d/u_cpu/u_dp/flags
add wave -group Display -radix hex $d/u_disp/mag $d/u_disp/neg $d/u_disp/err $d/seg $d/dp $d/dig_n
run -all
wave zoom full
