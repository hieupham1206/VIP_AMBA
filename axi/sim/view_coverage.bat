@echo off
if exist covhtmlreport\index.html (
    start covhtmlreport\index.html
) else (
    echo Coverage report not found! Run run_all_tests.bat first.
)
