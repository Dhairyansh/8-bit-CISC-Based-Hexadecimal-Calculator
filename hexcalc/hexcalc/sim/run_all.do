# Questa: in the transcript, cd to this sim folder, then:  do run_all.do
onerror {resume}
quit -sim
if {![file exists work]} { vlib work }
vlog -vlog01compat ../rtl/*.v ../tb/*.v
foreach t {tb_alu tb_multiplier tb_memory tb_cpu tb_keypad tb_calc_top} {
    vsim -onfinish stop -voptargs="+acc" work.$t
    run -all
    quit -sim
}
