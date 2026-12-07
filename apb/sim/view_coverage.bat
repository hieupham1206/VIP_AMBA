@echo off
REM  Mo report coverage HTML tren trinh duyet

if exist covhtmlreport\index.html (
    echo Opening coverage report...
    start covhtmlreport\index.html
) else (
    echo No coverage report found. Run 'run_questa.bat' first.
    pause
)
