@echo off
setlocal enabledelayedexpansion

REM  Chay regression tong cho ca 24 demo RTL cua VIP AMBA
REM  Chay cac bo RTL chuan, RTL bridge, RTL bat loi,
REM  IP AXI/AXI-Lite, ngoai vi AHB va cac bo core APB
REM  Merge coverage tong va xuat tom tat chung

echo ==============================================================================
echo        AMBA VIP OPEN-SOURCE RTL BENCHMARK REGRESSION TEST SUITE (24 DESIGNS)
echo ==============================================================================
echo  Standard Golden RTL Benchmarks:
echo    1. APB GPIO (Roa Logic / Apache 2.0)
echo    2. AHB3-Lite SRAM (Roa Logic / Apache 2.0)
echo    3. AXI4 RAM (Alex Forencich / MIT)
echo  Bridge ^& Multi-Bus Interconnect RTL Benchmarks:
echo    4. AHB to APB Bridge (Mohamed Shalan / Apache 2.0)
echo    5. AXI-Lite to APB Bridge (Dan Gisselquist ZipCPU / LGPL 3.0)
echo    6. 2x2 AXI4 Crossbar Interconnect (Alex Forencich / MIT)
echo    7. AXI4 to AHB Bridge (KasuganoSoraaa / MIT)
echo  Bug-Hunting ^& Academic RTL Benchmarks (Prefix: E_):
echo    8. E_apb_slave_dutt (Dutt Panchal / GitHub Academic APB Slave)
echo    9. E_ahb_slave_yadav (Sahithi Yadav / GitHub Academic AHB-Lite Slave)
echo   10. E_axi_ram_buggy (Bug-Injection AXI4 RAM Design)
echo   11. E_apb_uart_patra (Divyajyoti Patra / GitHub Academic APB UART)
echo  Extended AXI ^& AXI-Lite Suites:
echo   12. AXI-Lite RAM (Alex Forencich / MIT)
echo   13. AXI Pipeline Register Slice (Alex Forencich / MIT)
echo   14. AXI Elastic Sync FIFO (Alex Forencich / MIT)
echo   15. AXI4 to AXI4-Lite Protocol Adapter (Alex Forencich / MIT)
echo  Extended AHB3-Lite Suites:
echo   16. AHB3-Lite to APB4 Bridge (Roa Logic / Apache 2.0)
echo   17. AHB3-Lite Real-Time Timer (Roa Logic / Apache 2.0)
echo   18. AHB General Purpose IO (Mohamed Shalan Efabless / Apache 2.0)
echo   19. AHB3-Lite Memory Subsystem Controller (Roa Logic / Apache 2.0)
echo  Extended APB Peripheral Suites:
echo   20. APB 32-bit Timer Counter TCC32 (Mohamed Shalan Efabless / Apache 2.0)
echo   21. APB Pulse Width Modulator PWM (Stefano Coppola / GPL 3.0)
echo   22. APB4 Multi-Slave Bus Multiplexer (Roa Logic / Apache 2.0)
echo   23. APB 16550 Complete UART Controller (Roa Logic / Apache 2.0)
echo   24. APB Serial Peripheral Interface SPI Core (Qubitroics / MIT)
echo ==============================================================================

set ROOT_DIR=%cd%
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport
if not exist logs mkdir logs

echo.
echo ==============================================================================
echo [STAGE 1/24] Running APB GPIO Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\apb_gpio_roalogic
call run_apb_gpio.bat > %ROOT_DIR%\logs\apb_gpio_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB GPIO Suite Completed Successfully!
) else (
    echo [FAIL] APB GPIO Suite had issues! Check logs\apb_gpio_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 2/24] Running AHB SRAM Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_sram_roalogic
call run_ahb_sram.bat > %ROOT_DIR%\logs\ahb_sram_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB SRAM Suite Completed Successfully!
) else (
    echo [FAIL] AHB SRAM Suite had issues! Check logs\ahb_sram_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 3/24] Running AXI4 RAM Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axi_ram_forencich
call run_axi_ram.bat > %ROOT_DIR%\logs\axi_ram_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI4 RAM Suite Completed Successfully!
) else (
    echo [FAIL] AXI4 RAM Suite had issues! Check logs\axi_ram_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 4/24] Running AHB to APB Bridge Test Suite (Mohamed Shalan)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_to_apb_shalan
call run_ahb_to_apb.bat > %ROOT_DIR%\logs\ahb_to_apb_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB to APB Bridge Suite Completed Successfully!
) else (
    echo [FAIL] AHB to APB Bridge Suite had issues! Check logs\ahb_to_apb_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 5/24] Running AXI-Lite to APB Bridge Test Suite (ZipCPU)...
echo ==============================================================================
cd %ROOT_DIR%\axi_to_apb_zipcpu
call run_axi_to_apb.bat > %ROOT_DIR%\logs\axi_to_apb_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI-Lite to APB Bridge Suite Completed Successfully!
) else (
    echo [FAIL] AXI-Lite to APB Bridge Suite had issues! Check logs\axi_to_apb_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 6/24] Running 2x2 AXI4 Crossbar Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axi_crossbar_forencich
call run_axi_crossbar.bat > %ROOT_DIR%\logs\axi_crossbar_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] 2x2 AXI4 Crossbar Suite Completed Successfully!
) else (
    echo [FAIL] 2x2 AXI4 Crossbar Suite had issues! Check logs\axi_crossbar_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 7/24] Running AXI4 to AHB Bridge Test Suite (KasuganoSoraaa)...
echo ==============================================================================
cd %ROOT_DIR%\axi_to_ahb_kasugano
call run_axi_to_ahb.bat > %ROOT_DIR%\logs\axi_to_ahb_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI4 to AHB Bridge Suite Completed Successfully!
) else (
    echo [FAIL] AXI4 to AHB Bridge Suite had issues! Check logs\axi_to_ahb_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 8/24] Running E_apb_slave_dutt Bug-Hunting Suite (Dutt Panchal)...
echo ==============================================================================
cd %ROOT_DIR%\E_apb_slave_dutt
call run_apb_slave_dutt.bat > %ROOT_DIR%\logs\E_apb_slave_dutt_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] E_apb_slave_dutt Suite Completed! Check logs\E_apb_slave_dutt_regression.log
) else (
    echo [FAIL] E_apb_slave_dutt Suite error!
)

echo.
echo ==============================================================================
echo [STAGE 9/24] Running E_ahb_slave_yadav Bug-Hunting Suite (Sahithi Yadav)...
echo ==============================================================================
cd %ROOT_DIR%\E_ahb_slave_yadav
call run_ahb_slave_yadav.bat > %ROOT_DIR%\logs\E_ahb_slave_yadav_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] E_ahb_slave_yadav Suite Completed! Check logs\E_ahb_slave_yadav_regression.log
) else (
    echo [FAIL] E_ahb_slave_yadav Suite error!
)

echo.
echo ==============================================================================
echo [STAGE 10/24] Running E_axi_ram_buggy Bug-Hunting Suite...
echo ==============================================================================
cd %ROOT_DIR%\E_axi_ram_buggy
call run_axi_ram_buggy.bat > %ROOT_DIR%\logs\E_axi_ram_buggy_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] E_axi_ram_buggy Suite Completed! Check logs\E_axi_ram_buggy_regression.log
) else (
    echo [FAIL] E_axi_ram_buggy Suite error!
)

echo.
echo ==============================================================================
echo [STAGE 11/24] Running E_apb_uart_patra Bug-Hunting Suite (Divyajyoti Patra)...
echo ==============================================================================
cd %ROOT_DIR%\E_apb_uart_patra
call run_apb_uart_patra.bat > %ROOT_DIR%\logs\E_apb_uart_patra_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] E_apb_uart_patra Suite Completed! Check logs\E_apb_uart_patra_regression.log
) else (
    echo [FAIL] E_apb_uart_patra Suite error!
)

echo.
echo ==============================================================================
echo [STAGE 12/24] Running AXI-Lite RAM Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axil_ram_forencich
call run_axil_ram.bat > %ROOT_DIR%\logs\axil_ram_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI-Lite RAM Suite Completed Successfully!
) else (
    echo [FAIL] AXI-Lite RAM Suite had issues! Check logs\axil_ram_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 13/24] Running AXI Register Slice Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axi_register_forencich
call run_axi_register.bat > %ROOT_DIR%\logs\axi_register_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI Register Slice Suite Completed Successfully!
) else (
    echo [FAIL] AXI Register Slice Suite had issues! Check logs\axi_register_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 14/24] Running AXI FIFO Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axi_fifo_forencich
call run_axi_fifo.bat > %ROOT_DIR%\logs\axi_fifo_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI FIFO Suite Completed Successfully!
) else (
    echo [FAIL] AXI FIFO Suite had issues! Check logs\axi_fifo_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 15/24] Running AXI to AXI-Lite Adapter Test Suite (Alex Forencich)...
echo ==============================================================================
cd %ROOT_DIR%\axi_to_axil_forencich
call run_axi_to_axil.bat > %ROOT_DIR%\logs\axi_to_axil_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AXI to AXI-Lite Adapter Suite Completed Successfully!
) else (
    echo [FAIL] AXI to AXI-Lite Adapter Suite had issues! Check logs\axi_to_axil_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 16/24] Running AHB to APB Bridge Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_to_apb_roalogic
call run_ahb_to_apb_roalogic.bat > %ROOT_DIR%\logs\ahb_to_apb_roalogic_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB to APB Bridge (Roa Logic) Suite Completed Successfully!
) else (
    echo [FAIL] AHB to APB Bridge Suite had issues! Check logs\ahb_to_apb_roalogic_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 17/24] Running AHB Timer Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_timer_roalogic
call run_ahb_timer.bat > %ROOT_DIR%\logs\ahb_timer_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB Timer Suite Completed Successfully!
) else (
    echo [FAIL] AHB Timer Suite had issues! Check logs\ahb_timer_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 18/24] Running AHB GPIO Test Suite (Efabless)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_gpio_efabless
call run_ahb_gpio_efabless.bat > %ROOT_DIR%\logs\ahb_gpio_efabless_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB GPIO (Efabless) Suite Completed Successfully!
) else (
    echo [FAIL] AHB GPIO Suite had issues! Check logs\ahb_gpio_efabless_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 19/24] Running AHB Memory Controller Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\ahb_memory_roalogic
call run_ahb_memory.bat > %ROOT_DIR%\logs\ahb_memory_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] AHB Memory Controller Suite Completed Successfully!
) else (
    echo [FAIL] AHB Memory Controller Suite had issues! Check logs\ahb_memory_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 20/24] Running APB Timer Test Suite (Efabless)...
echo ==============================================================================
cd %ROOT_DIR%\apb_timer_efabless
call run_apb_timer_efabless.bat > %ROOT_DIR%\logs\apb_timer_efabless_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB Timer Suite Completed Successfully!
) else (
    echo [FAIL] APB Timer Suite had issues! Check logs\apb_timer_efabless_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 21/24] Running APB PWM Test Suite (Stefano Coppola)...
echo ==============================================================================
cd %ROOT_DIR%\apb_pwm_coppola
call run_apb_pwm.bat > %ROOT_DIR%\logs\apb_pwm_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB PWM Suite Completed Successfully!
) else (
    echo [FAIL] APB PWM Suite had issues! Check logs\apb_pwm_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 22/24] Running APB Mux Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\apb_mux_roalogic
call run_apb_mux.bat > %ROOT_DIR%\logs\apb_mux_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB Mux Suite Completed Successfully!
) else (
    echo [FAIL] APB Mux Suite had issues! Check logs\apb_mux_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 23/24] Running APB UART 16550 Test Suite (Roa Logic)...
echo ==============================================================================
cd %ROOT_DIR%\apb_uart_roalogic
call run_apb_uart_roalogic.bat > %ROOT_DIR%\logs\apb_uart_roalogic_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB UART 16550 Suite Completed Successfully!
) else (
    echo [FAIL] APB UART Suite had issues! Check logs\apb_uart_roalogic_regression.log
)

echo.
echo ==============================================================================
echo [STAGE 24/24] Running APB SPI Core Test Suite (Qubitroics)...
echo ==============================================================================
cd %ROOT_DIR%\apb_spi_qubit
call run_apb_spi.bat > %ROOT_DIR%\logs\apb_spi_regression.log 2>&1
if %ERRORLEVEL% equ 0 (
    echo [PASS] APB SPI Core Suite Completed Successfully!
) else (
    echo [FAIL] APB SPI Suite had issues! Check logs\apb_spi_regression.log
)

cd %ROOT_DIR%

echo.
echo ==============================================================================
echo [COVERAGE] Merging Master Unified Coverage Across All 24 Benchmark Demos...
echo ==============================================================================
copy /y apb_gpio_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_sram_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_ram_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_to_apb_shalan\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_to_apb_zipcpu\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_crossbar_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_to_ahb_kasugano\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y E_apb_slave_dutt\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y E_ahb_slave_yadav\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y E_axi_ram_buggy\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y E_apb_uart_patra\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axil_ram_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_register_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_fifo_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y axi_to_axil_forencich\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_to_apb_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_timer_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_gpio_efabless\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y ahb_memory_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y apb_timer_efabless\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y apb_pwm_coppola\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y apb_mux_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y apb_uart_roalogic\ucdb\*.ucdb ucdb\ >nul 2>&1
copy /y apb_spi_qubit\ucdb\*.ucdb ucdb\ >nul 2>&1

set ALL_UCDB=
for %%u in (ucdb\*.ucdb) do (
    if not "%%~nxu"=="master_regression.ucdb" (
        set ALL_UCDB=!ALL_UCDB! %%u
    )
)

vcover merge ucdb\master_regression.ucdb !ALL_UCDB!

echo.
echo ==============================================================================
echo       MASTER UNIFIED RTL CODE COVERAGE (24 HARDWARE DESIGNS - NO VIP)
echo ==============================================================================
vcover report -code bcesf -totals ucdb\master_regression.ucdb
vcover report -code bcesf -bydu ucdb\master_regression.ucdb
vcover report -code bcesf -totals -file cov_master_totals.txt ucdb\master_regression.ucdb
vcover report -code bcesf -bydu -file cov_du_breakdown.txt ucdb\master_regression.ucdb
vcover report -html -htmldir covhtmlreport ucdb\master_regression.ucdb

echo.
echo ==============================================================================
echo                     ALL RTL DEMO REGRESSIONS FINISHED!
echo ==============================================================================
echo  Total Demos Verified: 24 (AXI, AHB, APB, Bridges, Interconnects, Controllers)
echo  Unified UCDB Database: %ROOT_DIR%\ucdb\master_regression.ucdb
echo  Coverage Totals File : %ROOT_DIR%\cov_master_totals.txt
echo ==============================================================================
exit /b 0
