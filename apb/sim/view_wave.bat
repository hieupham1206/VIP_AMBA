@echo off
REM  Demo VIP APB - QuestaSim che do GUI
REM  Mo QuestaSim kem waveform

echo ==========================================
echo  APB VIP Demo - QuestaSim GUI
echo ==========================================

set TEST=apb_buggy_slave_test

REM Tao thu vien work
if not exist work (
    echo Compiling first...
    call run_questa.bat
)

REM Mo QuestaSim GUI voi waveform da luu
if exist vsim.wlf (
    echo Opening waveform viewer...
    vsim -view vsim.wlf -do wave.do
) else (
    echo No waveform file found. Run 'run_questa.bat' first.
    pause
)
