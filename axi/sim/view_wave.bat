@echo off
if exist axi_vip.vcd (
    gtkwave axi_vip.vcd
) else (
    if exist vsim.wlf (
        vsim -view vsim.wlf
    ) else (
        echo Waveform not found. Run a test first.
    )
)
