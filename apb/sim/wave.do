# wave.do - cau hinh waveform cho QuestaSim
# Cach dung: do wave.do (trong QuestaSim GUI)
# Hoac:      vsim -view vsim.wlf -do wave.do

# Xoa wave dang co
if {[catch {delete wave *}]} {}

# Clock & reset APB
add wave -noupdate -group "Clock & Reset" -color "Yellow" /tb_top/PCLK
add wave -noupdate -group "Clock & Reset" -color "Red"    /tb_top/PRESETn

# Tin hieu dieu khien APB
add wave -noupdate -group "APB Control" -color "Cyan"     /tb_top/apb_if_0/PSEL
add wave -noupdate -group "APB Control" -color "Cyan"     /tb_top/apb_if_0/PENABLE
add wave -noupdate -group "APB Control" -color "Green"    /tb_top/apb_if_0/PWRITE
add wave -noupdate -group "APB Control" -color "Orange"   /tb_top/apb_if_0/PREADY
add wave -noupdate -group "APB Control" -color "Red"      /tb_top/apb_if_0/PSLVERR

# Dia chi & du lieu APB
add wave -noupdate -group "APB Data" -radix hexadecimal -color "White"   /tb_top/apb_if_0/PADDR
add wave -noupdate -group "APB Data" -radix hexadecimal -color "Magenta" /tb_top/apb_if_0/PWDATA
add wave -noupdate -group "APB Data" -radix hexadecimal -color "Magenta" /tb_top/apb_if_0/PRDATA
add wave -noupdate -group "APB Data" -radix binary      -color "White"   /tb_top/apb_if_0/PSTRB
add wave -noupdate -group "APB Data" -radix binary      -color "White"   /tb_top/apb_if_0/PPROT

# Ben trong DUT
add wave -noupdate -group "DUT Internals" -color "Gray"   /tb_top/dut/word_addr
add wave -noupdate -group "DUT Internals" -color "Gray"   /tb_top/dut/wait_cnt
add wave -noupdate -group "DUT Internals" -color "Gray"   /tb_top/dut/in_wait_state
add wave -noupdate -group "DUT Internals" -color "Gray"   /tb_top/dut/slverr_reg

# Cau hinh cua so wave
configure wave -namecolwidth 250
configure wave -valuecolwidth 120
configure wave -timelineunits ns

# Zoom vua man hinh
wave zoom full

echo "=== Wave configuration loaded ==="
