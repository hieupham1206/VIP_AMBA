# Xoa cac file sinh ra khi mo phong (run_full_regression.ps1 / run_*.bat deu tao lai duoc).
# Cach dung: powershell -ExecutionPolicy Bypass -File scripts\clean_generated.ps1 [-WhatIf]
param([switch]$WhatIf)
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$targets = New-Object System.Collections.Generic.List[string]

# Cac file con sot o thu muc goc
'trash', 'ucdb', 'covhtmlreport', 'vcover.log', 'run_all_coverage.bat',
'rtl_demo\sim\scratch', 'rtl_demo\sim\run_and_merge_all.py',
'rtl_demo\sim\cov_master_details.txt', 'rtl_demo\sim\cov_master_totals.txt', 'rtl_demo\sim\cov_du_breakdown.txt' |
  ForEach-Object { if (Test-Path $_) { $targets.Add((Resolve-Path $_).Path) } }

# Thu vien da compile, log, coverage db/html (xilinx_lib la thu vien vendor dung san: giu lai)
Get-ChildItem -Recurse -Directory -Force |
  Where-Object { $_.FullName -notmatch '\\xilinx_lib(\\|$)' -and
                 ($_.Name -eq 'work' -or $_.Name -like 'work_*' -or $_.Name -like 'covhtmlreport*' -or $_.Name -eq 'logs' -or $_.Name -eq 'ucdb') } |
  ForEach-Object { $targets.Add($_.FullName) }
Get-ChildItem -Recurse -File -Force -Include *.vcd, *.wlf, transcript, vcover.log, cov_details.txt, compile_test.log, *.ucdb, vsim.dbg |
  Where-Object { $_.FullName -notmatch '\\xilinx_lib\\' } |
  ForEach-Object { $targets.Add($_.FullName) }

# Ket qua regression: chi giu cac file tom tat
if (Test-Path regression\results) {
  Get-ChildItem regression\results -Directory | ForEach-Object { $targets.Add($_.FullName) }
  Get-ChildItem regression\results -File |
    Where-Object { $_.Name -notin 'summary.txt', 'results.csv', 'rtl_cov_totals.txt', 'rtl_cov_bydu.txt' } |
    ForEach-Object { $targets.Add($_.FullName) }
}

$list = $targets | Sort-Object -Unique
$list = $list | Where-Object { $p = $_; -not ($list | Where-Object { $_ -ne $p -and $p.StartsWith($_ + '\') }) }
$before = (Get-ChildItem -Recurse -File -Force | Measure-Object Length -Sum).Sum
foreach ($p in $list) {
  if ($WhatIf) { $p.Replace($root + '\', '') } else { Remove-Item -LiteralPath $p -Recurse -Force -Confirm:$false }
}
$after = (Get-ChildItem -Recurse -File -Force | Measure-Object Length -Sum).Sum
"{0} items; project size {1:N0} MB -> {2:N0} MB" -f $list.Count, ($before / 1MB), ($after / 1MB)
