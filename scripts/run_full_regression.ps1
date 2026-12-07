# Regression day du cua project (QuestaSim):
#   powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1 [-Only apb,ahb,...] [-Seeds 12345,1,2,3]
# Test pass khi phan tong ket UVM report co UVM_ERROR = 0 va UVM_FATAL = 0.
# Ket qua nam trong regression\results\ (results.csv, summary.txt, cac report coverage).
param([string[]]$Only = @(), [string[]]$Seeds = @('12345','1','2','3'))
$Only  = @($Only  | ForEach-Object { $_ -split ',' } | Where-Object { $_ -ne '' })
$Seeds = @($Seeds | ForEach-Object { $_ -split ',' } | Where-Object { $_ -ne '' })
$baseSeed = '12345'

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$out  = Join-Path $root 'regression\results'
New-Item -ItemType Directory -Force $out | Out-Null

function Run-Cmd($dir, $cmdline, $log) {
  $p = Start-Process -FilePath cmd.exe -ArgumentList '/c', "$cmdline > `"$log`" 2>&1" -WorkingDirectory $dir -NoNewWindow -PassThru -Wait
  return $p.ExitCode
}
function Want($name) { return ($Only.Count -eq 0) -or ($Only -contains $name) }
# tat ca cac lan chay (spec, seed, ten log) cua mot bo test
function Get-Runs($s) {
  $r = @()
  foreach ($spec in $s.tests) { $r += [pscustomobject]@{ Spec = $spec; Seed = $baseSeed; Log = (($spec -split '@')[0]) -replace '#','_' } }
  foreach ($spec in @($s.rand)) {
    if (-not $spec) { continue }
    $ln = (($spec -split '@')[0]) -replace '#','_'
    foreach ($sd in @($baseSeed) + @($Seeds | Where-Object { $_ -ne $baseSeed })) {
      $r += [pscustomobject]@{ Spec = $spec; Seed = $sd; Log = $(if ($sd -eq $baseSeed) { $ln } else { "${ln}_s$sd" }) }
    }
  }
  return $r
}

# 1. Cac VIP chay rieng. Dang spec cua test: "test[#tag][@top[@plusargs]]"
# thu vien cua RTL IP Xilinx (vivado_ip/xilinx_rtl/compile_xilinx_rtl.do), tim
# sau work: cac bridge AHB cua Xilinx co mot entity VHDL ten ahb_if
$xilL = '-L work ' + (('unisim axi_infrastructure_v1_1_0 axi_register_slice_v2_1_37 axi_mmu_v2_1_35 generic_baseblocks_v2_1_2 ' +
  'fifo_generator_v13_2_15 axi_data_fifo_v2_1_37 axi_protocol_converter_v2_1_38 axi_clock_converter_v2_1_36 blk_mem_gen_v8_4_13 ' +
  'axi_dwidth_converter_v2_1_38 axi_crossbar_v2_1_39 axi_apb_bridge_v3_0_22 axi_ahblite_bridge_v3_0_32 ahblite_axi_bridge_v3_0_30 xil_defaultlib' -split ' ' |
  ForEach-Object { "-L $_" }) -join ' ')
$suites = @(
  @{ name='apb'; dir="$root\apb\sim"; top='work.tb_top';
     compile=@('vlib work',
       'vlog -sv -mfcu +acc +incdir+../sv +incdir+../sv/master +incdir+../sv/slave +incdir+../sv/seq_lib +incdir+../sv/checks +incdir+../sv/coverage +incdir+../sv/scoreboard +incdir+../sv/env +incdir+../tests +define+UVM_NO_DPI -cover bcesfx -L work ../sv/apb_pkg.sv ../tb/apb_slave_buggy.sv ../tb/apb_slave_mem.sv ../tb/tb_top.sv ../tb/apb_checker_selftest.sv');
     tests=@('apb_sanity_test','apb_burst_test','apb_random_test','apb_back2back_test','apb_addr_sweep_test','apb_regression_test',
             'apb_active_slave_test','apb_buggy_slave_test','apb_vip_sanity_test','apb_vip_master_error_test','apb_vip_slave_error_test',
             'apb_vip_cb_err_inj_test','apb_vip_ral_test','apb_vip_slave_cb_err_inj_test','apb_vip_perf_check_test',
             'apb_checker_selftest@work.tb_apb_chk_selftest');
     rand=@('apb_random_test','apb_vip_reset_test@work.tb_top@+VIP_RESET_AT=3003') },
  @{ name='ahb'; dir="$root\ahb\sim"; top='tb_top';
     compile=@('vlib work','vmap work work',
       'vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_if.sv',
       'vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_pkg.sv',
       'vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ../rtl/ahb_slave_buggy.sv ../rtl/ahb_slave_mem.sv',
       'vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_top.sv ../tb/ahb_checker_selftest.sv ../tb/tb_ahb_multi.sv');
     tests=@('ahb_sanity_test','ahb_single_rw_test','ahb_buggy_slave_test','ahb_wrap_1kb_test','ahb_active_slave_test',
             'ahb_err_inj_test','ahb_active_slave_wait_test','ahb_rtl_error_test',
             'ahb_cb_err_inj_test','ahb_ral_test','ahb_slave_seq_test','ahb_multi_ral_test@tb_ahb_multi',
             'ahb_locked_test','ahb_slave_cb_err_inj_test','ahb_regression_test','ahb_addr_sweep_test','ahb_perf_check_test',
             'ahb_checker_selftest@tb_ahb_chk_selftest');
     rand=@('ahb_random_burst_test','ahb_random_burst_test#vip@tb_top@+VIP_SLAVE_ACTIVE','ahb_multi_slave_test@tb_ahb_multi',
            'ahb_reset_test@tb_top@+VIP_RESET_AT=2003') },
  # bus du lieu 128 bit: thu vien rieng (virtual interface chi gan voi mot bo tham so)
  @{ name='ahb_w128'; dir="$root\ahb\sim"; top='work_w128.tb_ahb_multi';
     compile=@('vlib work_w128',
       'vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../sv ../sv/ahb_if.sv ../sv/ahb_pkg.sv',
       'vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_ahb_multi.sv');
     tests=@('ahb_multi_ral_test#w128');
     rand=@('ahb_multi_slave_test#w128') },
  @{ name='axi'; dir="$root\axi\sim"; top='work.tb_top';
     compile=@('vlib work',
       'vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx',
       'vlog -work work -f filelist_vip.f -L mtiUvm -timescale 1ns/1ps');
     tests=@('axi_sanity_test','axi_ooo_test','axi_rtl_test','axi_mixed_burst_test','axi_err_inj_test',
             'axi_exclusive_test','axi_lite_test','axi_unaligned_narrow_test',
             'axi_buggy_ram_test@work.tb_top@+AXI_DUT=BUGGY',
             'axi_vip_ooo_test@work.tb_vip','axi_vip_exclusive_test@work.tb_vip','axi_vip_err_resp_test@work.tb_vip',
             'axi_sanity_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE','axi_mixed_burst_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE',
             'axi_unaligned_narrow_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE',
             'axi_vip_ral_test@work.tb_vip','axi_vip_ral_corrupt_test@work.tb_vip','axi_vip_slave_seq_test@work.tb_vip',
             'axi_vip_slave_cb_err_inj_test@work.tb_vip','axi_vip_perf_check_test@work.tb_vip','axi_vip_lite_test@work.tb_vip','axi_regression_test','axi_regression_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE',
             'axi_checker_selftest@work.tb_axi_chk_selftest');
     rand=@('axi_random_test','axi_random_top_test',
            'axi_random_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE','axi_random_top_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE',
            'axi_vip_outstanding_test@work.tb_vip','axi_vip_reset_test@work.tb_vip@+VIP_RESET_AT=2003') },
  @{ name='axi_w128'; dir="$root\axi\sim"; top='work_w128.tb_vip';
     compile=@('vlib work_w128',
       'vlog -work work_w128 +define+AXI_IF_DATA_WIDTH=128 +define+AXI_MAX_DATA_WIDTH=128 +incdir+../sv +incdir+../sv/master +incdir+../sv/slave +incdir+../sv/env +incdir+../sv/seq_lib +incdir+../tests -L mtiUvm -timescale 1ns/1ps ../sv/axi_pkg.sv ../sv/axi_if.sv ../tb/tb_vip.sv');
     tests=@('axi_vip_ral_test#w128','axi_vip_ral_corrupt_test#w128');
     rand=@('axi_random_test#w128@work_w128.tb_vip@+VIP_SLAVE_ACTIVE','axi_random_top_test#w128@work_w128.tb_vip@+VIP_SLAVE_ACTIVE') },
  @{ name='amba'; dir="$root\amba\sim"; top='work.amba_tb_top';
     compile=@('vsim -c -do "do ../../vivado_ip/xilinx_rtl/compile_xilinx_rtl.do ../../vivado_ip/xilinx_rtl; quit -f"',
               'vlib work','vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx');
     # chuoi bridge (amba_tb_top) va SoC demo (amba_soc_tb, 3 master / 4 slave)
     tests=@('amba_system_test',
             'amba_fault_test#pstrb@work.amba_tb_top@+AMBA_FAULT=PSTRB',
             'amba_fault_test#pwdata@work.amba_tb_top@+AMBA_FAULT=PWDATA',
             'amba_bridge_burst_test', 'amba_bridge_resp_test', 'amba_bridge_wstrb_test',
             'amba_soc_perf_test@work.amba_soc_tb',
             'amba_soc_bridge_test@work.amba_soc_tb',
             'amba_soc_fault_test#awaddr@work.amba_soc_tb@+SOC_FAULT=AWADDR',
             'amba_soc_fault_test#hrdata@work.amba_soc_tb@+SOC_FAULT=HRDATA',
             'amba_soc_fault_test#psel@work.amba_soc_tb@+SOC_FAULT=PSEL',
             "amba_xil_soc_perf_test@work.amba_xil_soc_tb@$xilL");
     rand=@('amba_soc_test@work.amba_soc_tb', 'amba_soc_wait_test@work.amba_soc_tb',
            "amba_xil_soc_test@work.amba_xil_soc_tb@$xilL", "amba_xil_soc_wait_test@work.amba_xil_soc_tb@$xilL") }
)

$logDirs = @()
# UCDB cua cac lan chay truoc khong duoc lan vao functional coverage da merge
foreach ($d in @($suites | Where-Object { Want $_.name } | ForEach-Object { $_.dir } | Select-Object -Unique)) {
  Get-ChildItem (Join-Path $d 'ucdb') -Filter *.ucdb -ErrorAction SilentlyContinue | Remove-Item -Force
}
foreach ($s in $suites) {
  if (-not (Want $s.name)) { continue }
  $sd = Join-Path $out $s.name
  New-Item -ItemType Directory -Force $sd, (Join-Path $s.dir 'ucdb') | Out-Null
  Get-ChildItem $sd -Filter *.log -ErrorAction SilentlyContinue | Remove-Item -Force
  $i = 0
  foreach ($c in $s.compile) { $i++; $rc = Run-Cmd $s.dir $c (Join-Path $sd "compile_$i.log"); "[$($s.name)] compile step $i rc=$rc" }
  foreach ($run in Get-Runs $s) {
    $parts = $run.Spec -split '@'
    $t = ($parts[0] -split '#')[0]
    $top   = if ($parts.Count -gt 1) { $parts[1] } else { $s.top }
    $extra = if ($parts.Count -gt 2) { $parts[2] } else { '' }
    $lname = $run.Log
    $cmd = "vsim -c -coverage -voptargs=`"+cover=bcesfx +acc`" -sv_seed $($run.Seed) -do `"coverage save -onexit ucdb/$lname.ucdb; run -all; quit -f`" $top +UVM_TESTNAME=$t $extra"
    $rc = Run-Cmd $s.dir $cmd (Join-Path $sd "$lname.log")
    "[$($s.name)] $lname (seed $($run.Seed)) done"
  }
  $logDirs += $sd
}

# Functional coverage cua tung VIP: cac covergroup trong collector cua no, merge tren
# cac lan chay 32 bit cua bo test (ban build 128 bit co bin size khac)
foreach ($v in 'apb','ahb','axi') {
  if (-not (Want $v)) { continue }
  $simdir = "$root\$v\sim"
  $u = @(Get-ChildItem "$simdir\ucdb" -Filter *.ucdb -ErrorAction SilentlyContinue | Where-Object Name -notmatch 'w128')
  if ($u.Count -eq 0) { continue }
  Push-Location $simdir
  vcover merge -out "ucdb\func_merged_$v.ucdb_all" @($u.FullName) | Out-Null
  vcover report -cvg -file (Join-Path $out "func_cov_$v.txt") "ucdb\func_merged_$v.ucdb_all" | Out-Null
  vcover report -cvg -details -file (Join-Path $out "func_cov_${v}_bins.txt") "ucdb\func_merged_$v.ucdb_all" | Out-Null
  Pop-Location
  "Functional coverage ($v): $(Join-Path $out "func_cov_$v.txt")"
}

# 2. Cac bo test RTL (moi bo giu run_*.bat va logs\ rieng)
$jobs = @()
if (Want 'rtl_demo') {
  Get-ChildItem "$root\rtl_demo\sim" -Directory | Where-Object { $_.Name -notin 'scratch','logs','ucdb','covhtmlreport','work' } | ForEach-Object {
    $bat = Get-ChildItem $_.FullName -Filter 'run_*.bat' | Select-Object -First 1
    if ($bat) { $jobs += [pscustomobject]@{ Group='rtl_demo'; Name=$_.Name; Dir=$_.FullName; Bat=$bat.Name } }
  }
}
foreach ($g in 'lattice_ip','vivado_ip') {
  if (-not (Want $g)) { continue }
  Get-ChildItem "$root\$g" -Directory | ForEach-Object {
    $sim = Join-Path $_.FullName 'sim'
    if (Test-Path "$sim\run_questa.bat") { $jobs += [pscustomobject]@{ Group=$g; Name=$_.Name; Dir=$sim; Bat='run_questa.bat' } }
  }
}
$expected = @{}   # thu muc log -> ten cac test liet ke trong dong "set TESTS=" cua bo test
foreach ($j in $jobs) {
  $logdir = Join-Path $j.Dir 'logs'
  if (Test-Path $logdir) { Get-ChildItem $logdir -Filter *.log | Where-Object Name -notmatch '^compile' | Remove-Item -Force }
  # UCDB cu tu cac lan chay truoc khong duoc lan vao coverage da merge
  $ucdbdir = Join-Path $j.Dir 'ucdb'
  if (Test-Path $ucdbdir) { Get-ChildItem $ucdbdir -Filter *.ucdb | Remove-Item -Force }
  $m = Select-String -Path (Join-Path $j.Dir $j.Bat) -Pattern '^\s*set TESTS=(.+)$' | Select-Object -First 1
  if ($m) { $expected[$logdir] = @($m.Matches[0].Groups[1].Value.Trim() -split '\s+') }
  else {   # cac script goi vsim moi test mot lan: "-l logs/<test>.log"
    $names = @(Select-String -Path (Join-Path $j.Dir $j.Bat) -Pattern '-l logs[/\\](\w+)\.log' -AllMatches |
               ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch '^compile' })
    if ($names.Count) { $expected[$logdir] = $names }
  }
  $p = Start-Process -FilePath cmd.exe -ArgumentList '/c', ".\$($j.Bat)" -WorkingDirectory $j.Dir `
         -RedirectStandardOutput (Join-Path $out "$($j.Group)__$($j.Name).runlog") -RedirectStandardError (Join-Path $out "$($j.Group)__$($j.Name).err") -NoNewWindow -PassThru -Wait
  "[$($j.Group)] $($j.Name) done"
  $logDirs += $logdir
}

# 3. Danh gia log
$rows = foreach ($d in $logDirs) {
  if (-not (Test-Path $d)) { continue }
  foreach ($f in Get-ChildItem $d -Filter *.log -File | Where-Object { $_.Name -notmatch '^compile' -and $_.Name -notmatch '^debug' -and $_.Name -notmatch '^cov_exclude' }) {
    $txt = Get-Content $f.FullName -Raw
    $err = if ($txt -match 'UVM_ERROR\s*:\s*(\d+)') { [int]$Matches[1] } else { -1 }
    $fat = if ($txt -match 'UVM_FATAL\s*:\s*(\d+)') { [int]$Matches[1] } else { -1 }
    $bugs = ([regex]::Matches($txt, 'BUG DETECTED: (\S+)') | ForEach-Object { $_.Groups[1].Value }) -join ' '
    $group = if ($d -like "$out*") { 'vip_' + (Split-Path $d -Leaf) } elseif ($d -like '*\rtl_demo\*') { 'rtl_demo' } elseif ($d -like '*\lattice_ip\*') { 'lattice_ip' } else { 'vivado_ip' }
    $suite = if ($group -like 'vip_*') { Split-Path $d -Leaf } else { Split-Path (Split-Path $d -Parent) -Leaf }
    if ($suite -eq 'sim') { $suite = Split-Path (Split-Path (Split-Path $d -Parent) -Parent) -Leaf }
    $seed = if ($txt -match 'Sv_Seed\s*=\s*(\d+)') { $Matches[1] } elseif ($f.BaseName -match '_s(\d+)$') { $Matches[1] } elseif ($group -like 'vip_*') { $baseSeed } else { '' }
    [pscustomobject]@{
      Group = $group; Suite = $suite; Test = $f.BaseName; Seed = $seed
      UVM_ERROR = $err; UVM_FATAL = $fat
      Result = if ($err -eq 0 -and $fat -eq 0) { 'PASS' } else { 'FAIL' }
      BugsDetected = $bugs
    }
  }
}
# test khong tao ra log nao (crash truoc khi vsim chay, go sai ten trong danh sach) tinh la fail
$rows = @($rows)
foreach ($d in $expected.Keys) {
  foreach ($t in $expected[$d]) {
    if (-not (Test-Path (Join-Path $d "$t.log"))) {
      $rows += [pscustomobject]@{ Group = if ($d -like '*\rtl_demo\*') { 'rtl_demo' } elseif ($d -like '*\lattice_ip\*') { 'lattice_ip' } else { 'vivado_ip' }
        Suite = Split-Path (Split-Path $d -Parent) -Leaf; Test = $t; Seed = ''; UVM_ERROR = -1; UVM_FATAL = -1; Result = 'FAIL'; BugsDetected = 'NO_LOG' }
    }
  }
}
foreach ($s in $suites) {
  if (-not (Want $s.name)) { continue }
  foreach ($run in Get-Runs $s) {
    $lname = $run.Log
    if (-not (Test-Path (Join-Path (Join-Path $out $s.name) "$lname.log"))) {
      $rows += [pscustomobject]@{ Group = 'vip_' + $s.name; Suite = $s.name; Test = $lname; Seed = $run.Seed; UVM_ERROR = -1; UVM_FATAL = -1; Result = 'FAIL'; BugsDetected = 'NO_LOG' }
    }
  }
}
$rows | Export-Csv (Join-Path $out 'results.csv') -NoTypeInformation -Encoding UTF8
$summary = @($rows | Group-Object Group | ForEach-Object {
  "{0,-12} tests={1,3}  pass={2,3}  fail={3,3}" -f $_.Name, $_.Count, @($_.Group | Where-Object Result -eq 'PASS').Count, @($_.Group | Where-Object Result -eq 'FAIL').Count
})
$summary += "TOTAL        tests={0,3}  pass={1,3}  fail={2,3}" -f $rows.Count, @($rows | Where-Object Result -eq 'PASS').Count, @($rows | Where-Object Result -eq 'FAIL').Count
$summary | Set-Content (Join-Path $out 'summary.txt') -Encoding UTF8
$summary
$rows | Where-Object Result -eq 'FAIL' | Format-Table Group, Suite, Test, Seed, UVM_ERROR, UVM_FATAL -AutoSize

# 4. Merge RTL coverage cua cac thiet ke (UCDB chi gom DUT)
if (Want 'rtl_demo') {
  $u = Get-ChildItem "$root\rtl_demo\sim\*\ucdb\*_merged.ucdb" -ErrorAction SilentlyContinue
  if ($u) {
    Push-Location $out
    # -ignoredusig: mot so unit RTL duoc hai bo test compile (vi du apb_gpio trong ahb_to_apb_roalogic)
    # voi option khac nhau; neu khong co flag nay vcover lang le bo coverage cua mot bo test cho unit do
    vcover merge -ignoredusig -log vcover.log rtl_master.ucdb @($u.FullName) | Out-Null
    vcover report -code bcesf -totals -file rtl_cov_totals.txt rtl_master.ucdb | Out-Null
    vcover report -code bcesf -bydu   -file rtl_cov_bydu.txt   rtl_master.ucdb | Out-Null
    Pop-Location
    "Merged RTL coverage: $(Join-Path $out 'rtl_cov_totals.txt')"
  }
}
