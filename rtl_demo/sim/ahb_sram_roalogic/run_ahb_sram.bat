@echo off
setlocal enabledelayedexpansion

REM  Script chay test SRAM AHB (Roa Logic) bang QuestaSim

echo ============================================================
echo   RUNNING AHB SRAM (Roa Logic Open-Source RTL) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AHB_DIR=..\..\..\ahb
set RTL_DIR=..\..\ahb_sram_roalogic

echo.
echo [1/3] Compiling AHB VIP (No Coverage) + Roa Logic SRAM (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv -l logs\compile_if.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb_if compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb_pkg compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work %RTL_DIR%\ahb3lite_pkg.sv -l logs\compile_pkg.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb3lite_pkg compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work %RTL_DIR%\rl_ram_1r1w.sv -l logs\compile_ram_prim.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] rl_ram_1r1w compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+%RTL_DIR% %RTL_DIR%\ahb3lite_sram1rw.sv -l logs\compile_sram.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb3lite_sram1rw compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\tests +incdir+%AHB_DIR%\sv +incdir+.\tests tb_ahb_sram.sv -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] tb_ahb_sram compile failed! & exit /b 1 )

echo [OK] All compilations successful!

REM Chay test duoc chi dinh hoac ca 5 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=ahb_sram_basic_test ahb_sram_burst_wrap_test ahb_sram_pipelined_stress_test ahb_sram_multi_size_test ahb_sram_random_test ahb_sram_rand_xfer_test ahb_sram_incr_offset_test ahb_sram_wrap_size_test ahb_sram_busy_test ahb_sram_vip_rand_test ahb_sram_vip_stress_test
) else (
    set TESTS=%RUN_TEST%
)

echo.
echo [2/3] Executing Test Suite...
for %%T in (%TESTS%) do (
    echo.
    echo ------------------------------------------------------------
    echo  Running %%T ...
    echo ------------------------------------------------------------
    vsim -c -coverage -voptargs="+acc" tb_ahb_sram +UVM_TESTNAME=%%T ^
      -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" ^
      -l logs\%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%T PASSED
    ) else (
        echo [FAIL] %%T FAILED - Check logs\%%T.log
    )
)

echo.
echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\ahb_sram_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\ahb_sram_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_sram_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_sram_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_sram_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_sram_merged.ucdb
echo [DONE] AHB SRAM Verification Completed.
exit /b 0
