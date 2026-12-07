@echo off
REM  Demo VIP APB - QuestaSim tren Windows
REM  Bam mot lan: compile + mo phong + coverage

echo ==========================================
echo  APB VIP Demo - QuestaSim
echo ==========================================
echo.

REM Cau hinh
set TEST=%1
if "%TEST%"=="" set TEST=apb_buggy_slave_test
set VERBOSITY=UVM_MEDIUM
set SEED=12345

REM Tao thu vien work
echo [1/4] Creating work library...
if exist work rmdir /s /q work
vlib work
if %ERRORLEVEL% neq 0 (
    echo ERROR: vlib failed!
    pause
    exit /b 1
)

REM Compile
echo.
echo [2/4] Compiling design with code coverage...
vlog -sv -mfcu +acc ^
  +incdir+../sv ^
  +incdir+../sv/master ^
  +incdir+../sv/slave ^
  +incdir+../sv/seq_lib ^
  +incdir+../sv/checks ^
  +incdir+../sv/coverage ^
  +incdir+../sv/scoreboard ^
  +incdir+../sv/env ^
  +incdir+../tests ^
  +define+UVM_NO_DPI ^
  -cover bcesfx ^
  -L work ^
  ../sv/apb_pkg.sv ^
  ../tb/apb_slave_buggy.sv ^
  ../tb/apb_slave_mem.sv ^
  ../tb/tb_top.sv ^
  -l logs/compile.log
if %ERRORLEVEL% neq 0 (
    echo ERROR: Compilation failed! Check logs/compile.log
    pause
    exit /b 1
)
echo    Compile OK!

REM Tao thu muc logs
if not exist logs mkdir logs
if not exist covhtmlreport mkdir covhtmlreport

REM Mo phong
echo.
echo [3/4] Running simulation: %TEST% ...
vsim -c -coverage -voptargs="+cover=bcesfx +acc" ^
  -do "coverage save -onexit ucdb/%TEST%.ucdb; run -all; quit -f" ^
  +UVM_TESTNAME=%TEST% ^
  +UVM_VERBOSITY=%VERBOSITY% ^
  -sv_seed %SEED% ^
  -l logs/sim_%TEST%.log ^
  work.tb_top
if %ERRORLEVEL% neq 0 (
    echo ERROR: Simulation failed! Check logs/sim_%TEST%.log
    pause
    exit /b 1
)
echo    Simulation complete!

REM Xuat report coverage HTML
echo.
echo [4/4] Generating HTML coverage report...
if not exist ucdb mkdir ucdb
vcover report -html -htmldir covhtmlreport ucdb/%TEST%.ucdb
if %ERRORLEVEL% neq 0 (
    echo WARNING: HTML report generation had issues
) else (
    echo    HTML report generated: covhtmlreport\index.html
)

echo.
echo ==========================================
echo  DONE! Results:
echo    Log:      logs\sim_%TEST%.log
echo    Coverage: covhtmlreport\index.html
echo    UCDB:     ucdb\%TEST%.ucdb
echo ==========================================
echo.
echo To view waveforms, run:
echo   vsim -view vsim.wlf -do wave.do
echo.
