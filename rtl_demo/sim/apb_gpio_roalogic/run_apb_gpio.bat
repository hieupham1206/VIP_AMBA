@echo off
setlocal enabledelayedexpansion

REM  Script chay test APB GPIO bang QuestaSim kem RTL coverage

echo ============================================================
echo   RUNNING APB GPIO (Roa Logic Open-Source RTL) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set APB_DIR=..\..\..\apb
set RTL_DIR=..\..\apb_gpio_roalogic

echo.
echo [1/3] Compiling APB VIP (No Coverage) + apb_gpio.sv (RTL Coverage) ...
vlog -sv -mfcu +acc ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv\coverage ^
  +incdir+%APB_DIR%\sv\scoreboard ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\tests ^
  +define+UVM_NO_DPI ^
  -L work ^
  %APB_DIR%\sv\apb_pkg.sv ^
  -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] APB VIP compilation failed! & exit /b 1 )

vlog -sv -mfcu +acc -cover bcesfx -L work ^
  %RTL_DIR%\apb_gpio.sv ^
  -l logs\compile_rtl.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] RTL compilation failed! & exit /b 1 )

vlog -sv -mfcu +acc ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv\coverage ^
  +incdir+%APB_DIR%\sv\scoreboard ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\tests ^
  +incdir+.\tests ^
  +incdir+%RTL_DIR% ^
  +define+UVM_NO_DPI ^
  -L work ^
  tb_apb_gpio.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 4 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=apb_gpio_basic_test apb_gpio_sparse_test apb_gpio_random_test apb_gpio_registers_test apb_gpio_ral_test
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
    vsim -c -coverage -voptargs="+acc" tb_apb_gpio +UVM_TESTNAME=%%T ^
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
vcover merge ucdb\apb_gpio_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\apb_gpio_merged.ucdb
vcover report -code bcesf -bydu ucdb\apb_gpio_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\apb_gpio_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\apb_gpio_merged.ucdb
echo [DONE] APB GPIO Verification Completed.
exit /b 0
