@echo off
setlocal enabledelayedexpansion

REM  Run ALL 5 Lattice Radiant IP Verifications

echo.
echo ############################################################
echo #  LATTICE RADIANT IP - FULL REGRESSION SUITE              #
echo #  5 IPs: ahb_2_apb, ahb_feedthrough, ahb_inter,          #
echo #         apb_feed, apb_inter                              #
echo ############################################################
echo.

set TOTAL_PASS=0
set TOTAL_FAIL=0
set IP_LIST=ahb_2_apb ahb_feedthrough ahb_inter apb_feed apb_inter

for %%I in (%IP_LIST%) do (
    echo.
    echo ============================================================
    echo   STARTING: %%I
    echo ============================================================
    pushd %%I\sim
    call run_questa.bat
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%I - ALL TESTS PASSED
        set /a TOTAL_PASS+=1
    ) else (
        echo [FAIL] %%I - SOME TESTS FAILED
        set /a TOTAL_FAIL+=1
    )
    popd
)

echo.
echo ############################################################
echo #  LATTICE RADIANT IP - FULL REGRESSION SUMMARY            #
echo ############################################################
echo   Total IPs Passed : %TOTAL_PASS% / 5
echo   Total IPs Failed : %TOTAL_FAIL% / 5
echo ############################################################
echo.

if %TOTAL_FAIL% gtr 0 (exit /b 1) else (exit /b 0)
