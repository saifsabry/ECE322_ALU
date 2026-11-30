vlib work
vlog cells.v ops.v tb_alu.v
vsim -voptargs=+acc work.tb_alu
add wave -divider Inputs
add wave -radix decimal sim:/tb_alu/A sim:/tb_alu/B
add wave -radix binary  sim:/tb_alu/M
add wave -divider Outputs
add wave -radix decimal sim:/tb_alu/C
add wave sim:/tb_alu/SF sim:/tb_alu/ZF sim:/tb_alu/DZF
add wave -divider Expected
add wave -radix decimal sim:/tb_alu/exp
run -all
wave zoom full
