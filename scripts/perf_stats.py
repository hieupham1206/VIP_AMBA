#!/usr/bin/env python3
"""System performance over several seeds and one-factor sweeps.

Runs the SoC performance tests of amba/sim with several seeds, reads the
"AMBA SYSTEM PERFORMANCE" table of every run and reports, for every port and
figure, the mean and the sample standard deviation over the seeds, together
with the bus reported as the most stalled one in each run.

Every run also prints the raw counters of the monitors (+VIP_PERF_RAW). From
them the mean number of transactions in flight on a bus is lat_sum / cycles
(Little's law, L = lambda * W), reported as wr_L and rd_L.

Experiments (first SoC: amba_soc_tb, Xilinx SoC: amba_xil_soc_tb)
  base_open : amba_soc_perf_test
  base_xil  : amba_xil_soc_perf_test
  apbwait   : amba_soc_sweep_test, +SOC_APB_WAIT  = 0, 2, 4, 8
  memdelay  : amba_soc_sweep_test, +SOC_MEM_DELAY = 0, 4, 8, 16
  syncdepth : amba_soc_sweep_test, +SOC_APB_WAIT=0, bridge SYNC_DEPTH = 3, 4, 5, 6
  threads   : amba_soc_sweep_test, +SOC_STREAMS = 1, 2, 4, 8, 16 with crossbar S_THREADS = 2 and 16
  issue     : amba_soc_sweep_test, +SOC_STREAMS = 8 with crossbar M_ISSUE = 4 and 16
  cpu1idle  : amba_soc_sweep_test, both CPUs active, then +SOC_CPU1_IDLE (cpu0 alone)
  xil_accept: amba_xil_soc_sweep_test, crossbar read/write acceptance = 2, 4, 8
  xil_target: amba_xil_soc_sweep_test, cpu0 traffic to both outputs, to axi_mem only, to ahb_mem only

Usage: python scripts/perf_stats.py [--exp base_open,...] [--seeds 1,2,...] [--jobs 3]
Results: regression/perfstats/<experiment>.txt and .csv (mean, standard deviation
and half-width of the 95% confidence interval of the mean, Student t), and
<experiment>_seeds.csv with the value of every seed (paired comparisons)
The amba suite must be compiled (scripts/run_full_regression.ps1 -Only amba).
"""
import argparse, csv, os, re, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIM = os.path.join(ROOT, 'amba', 'sim')
OUT = os.path.join(ROOT, 'regression', 'perfstats')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from perf_validation import XIL

FIGS = ['wr_mbps', 'rd_mbps', 'util', 'stall', 'longest', 'wr_lat', 'wr_lat_max', 'rd_lat', 'rd_lat_max',
        'outst', 'peak']
RAWF = ['wr_n', 'rd_n', 'wr_L', 'rd_L', 'wr_bpt', 'rd_bpt']   # so luong, so dang bay trung binh, so byte moi transaction
RAW = re.compile(r'PERF_RAW \S*\.env\.(\w+)_env\.perf_mon cycles=(\d+) .*?wr_bytes=(\d+) rd_bytes=(\d+) '
                 r'wr_count=(\d+) rd_count=(\d+) wr_lat_sum=(\d+) rd_lat_sum=(\d+)')
ROW = re.compile(r'\[AMBA_SYS_PERF\]\s+(\w+)\s+(AXI|AHB|APB)\s+(MASTER|SLAVE|MONITOR)\s+([\d.]+)\s+([\d.]+)\s+'
                 r'([\d.]+)\s+([\d.]+)\s+(\d+)\s+([\d.]+)\s*/\s*(\d+)\s+([\d.]+)\s*/\s*(\d+)\s+(\d+)\s+([\d.]+)')
STALLED = re.compile(r'most stalled bus : (\w+)')
# t(0.975, n - 1) cho khoang tin cay 95% cua gia tri trung binh qua n seed
T975 = {2: 12.706, 3: 4.303, 4: 3.182, 5: 2.776, 6: 2.571, 7: 2.447, 8: 2.365, 9: 2.306, 10: 2.262,
        11: 2.228, 12: 2.201, 13: 2.179, 14: 2.160, 15: 2.145, 16: 2.131, 17: 2.120, 18: 2.110, 19: 2.101,
        20: 2.093}

# point = (nhan, plusargs, cac override tham so -G dua cho vopt)
XBAR_X = '/amba_xil_soc_tb/u_xbar/inst/'
EXPS = {
    'base_open': ('amba_soc_tb', 'amba_soc_perf_test', '', [('', '', '')]),
    'base_xil':  ('amba_xil_soc_tb', 'amba_xil_soc_perf_test', XIL, [('', '', '')]),
    'apbwait':   ('amba_soc_tb', 'amba_soc_sweep_test', '', [('%d' % v, '+SOC_APB_WAIT=%d' % v, '') for v in (0, 2, 4, 8)]),
    'memdelay':  ('amba_soc_tb', 'amba_soc_sweep_test', '', [('%d' % v, '+SOC_MEM_DELAY=%d' % v, '') for v in (0, 4, 8, 16)]),
    'syncdepth': ('amba_soc_tb', 'amba_soc_sweep_test', '',
                  [('%d' % v, '+SOC_APB_WAIT=0', '-GBRIDGE_SYNC_DEPTH=%d' % v) for v in (3, 4, 5, 6)]),
    'threads':   ('amba_soc_tb', 'amba_soc_sweep_test', '',
                  [('s%d_t%d' % (s, t), '+SOC_STREAMS=%d' % s, '-GXBAR_S_THREADS=%d' % t)
                   for t in (2, 16) for s in (1, 2, 4, 8, 16)]),
    'issue':     ('amba_soc_tb', 'amba_soc_sweep_test', '',
                  [('s%d_i%d' % (s, i), '+SOC_STREAMS=%d' % s, '-GXBAR_M_ISSUE=%d' % i)
                   for i in (4, 16) for s in (8,)]),
    'cpu1idle':  ('amba_soc_tb', 'amba_soc_sweep_test', '', [('both', '', ''), ('cpu1idle', '+SOC_CPU1_IDLE', '')]),
    'xil_accept': ('amba_xil_soc_tb', 'amba_xil_soc_sweep_test', XIL,
                   [('%d' % v, '', '-G%sC_S_AXI_READ_ACCEPTANCE=%d -G%sC_S_AXI_WRITE_ACCEPTANCE=%d' % (XBAR_X, v, XBAR_X, v))
                    for v in (2, 4, 8)]),
    'xil_target': ('amba_xil_soc_tb', 'amba_xil_soc_sweep_test', XIL,
                   [('both', '', ''), ('mem', '+XIL_CPU_TARGET=mem', ''), ('ahb', '+XIL_CPU_TARGET=ahb', '')]),
}


def sh(cmd, log):
    with open(log, 'w', encoding='utf-8', errors='replace') as f:
        return subprocess.run(cmd, cwd=SIM, shell=True, stdout=f, stderr=subprocess.STDOUT).returncode


def parse(log):
    txt = open(log, errors='replace').read()
    ok = re.search(r'UVM_ERROR :\s*0\b', txt) and re.search(r'UVM_FATAL :\s*0\b', txt)
    rows = {}
    for m in ROW.finditer(txt):
        g = m.groups()
        rows[g[0]] = dict(zip(FIGS, map(float, g[3:])))
        rows[g[0]]['bus'] = '%s %s' % (g[1], g[2])
    for m in RAW.finditer(txt):
        port = m.group(1)
        if port not in rows:
            continue
        cyc, wb, rb, wn, rn, wl, rl = map(int, m.groups()[1:])
        rows[port].update(wr_n=wn, rd_n=rn, wr_L=wl / cyc if cyc else 0.0, rd_L=rl / cyc if cyc else 0.0,
                          wr_bpt=wb / wn if wn else 0.0, rd_bpt=rb / rn if rn else 0.0)
    st = STALLED.search(txt)
    return bool(ok), rows, st.group(1) if st else ''


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--exp', default=','.join(EXPS))
    ap.add_argument('--seeds', default='1,2,3,4,5,6,7,8,9,10')
    ap.add_argument('--jobs', type=int, default=3)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    seeds = a.seeds.split(',')
    opts = {}                             # moi (top, bo tham so) mot design da optimise
    for e in a.exp.split(','):
        top, _, libs, points = EXPS[e]
        for _, _, g in points:
            if (top, g) not in opts:
                opts[(top, g)] = '%s_opt%d' % (top, len([k for k in opts if k[0] == top]))
                sh('vopt +acc=npr %s %s %s -o %s' % (libs, g, top, opts[(top, g)]),
                   os.path.join(OUT, 'vopt_%s.log' % opts[(top, g)]))
    for e in a.exp.split(','):
        top, test, libs, points = EXPS[e]
        runs = [(p, s) for p in points for s in seeds]

        def one(run):
            (label, plus, g), seed = run
            log = os.path.join(OUT, '%s_%s_s%s.log' % (e, label or 'base', seed))
            sh('vsim -c %s %s -sv_seed %s +UVM_TESTNAME=%s +VIP_PERF_RAW %s -do "run -all; quit -f"' %
               (libs, opts[(top, g)], seed, test, plus), log)
            return run, parse(log)

        with ThreadPoolExecutor(max_workers=a.jobs) as ex:
            res = list(ex.map(one, runs))
        lines, table = [], []
        for label, plus, g in points:
            got = [r for (pt, s), r in res if pt[0] == label]
            bad = sum(1 for ok, _, _ in got if not ok)
            ports = got[0][1].keys() if got else []
            stalled = {}
            for _, _, sb in got: stalled[sb] = stalled.get(sb, 0) + 1
            lines.append('== %s %s: %d seeds, %d failing runs, most stalled bus: %s' % (
                e, ' '.join(x for x in (plus, g) if x) or '(defaults)', len(got), bad, ', '.join('%s x%d' % kv for kv in sorted(stalled.items()))))
            for port in ports:
                vals = {f: [r[1][port][f] for r in got if port in r[1] and f in r[1][port]] for f in FIGS + RAWF}
                vals = {f: v for f, v in vals.items() if v}
                ms = {f: (statistics.mean(v), statistics.stdev(v) if len(v) > 1 else 0.0) for f, v in vals.items()}
                lines.append('  %-9s %-12s ' % (port, got[0][1][port]['bus']) + '  '.join(
                    '%s %.1f±%.1f' % (f, m, sd) for f, (m, sd) in ms.items()))
                table.append(dict(exp=e, point=label or 'base', port=port, bus=got[0][1][port]['bus'],
                                  **{f + '_mean': round(ms[f][0], 3) for f in ms},
                                  **{f + '_sd': round(ms[f][1], 3) for f in ms},
                                  **{f + '_ci95': round(T975.get(len(vals[f]), 1.96) * ms[f][1] / len(vals[f]) ** 0.5, 3)
                                     for f in ms if len(vals[f]) > 1}))
        with open(os.path.join(OUT, e + '.txt'), 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines) + '\n')
        if table:
            with open(os.path.join(OUT, e + '.csv'), 'w', newline='', encoding='utf-8') as f:
                w = csv.DictWriter(f, fieldnames=list(table[0].keys()))
                w.writeheader()
                w.writerows(table)
        per_seed = [dict(exp=e, point=pt[0] or 'base', seed=s, port=port,
                         **{f: r[port][f] for f in FIGS + RAWF if f in r[port]})
                    for (pt, s), (ok, r, _) in res if ok for port in r]
        if per_seed:
            with open(os.path.join(OUT, e + '_seeds.csv'), 'w', newline='', encoding='utf-8') as f:
                w = csv.DictWriter(f, fieldnames=['exp', 'point', 'seed', 'port'] + FIGS + RAWF, restval='')
                w.writeheader()
                w.writerows(per_seed)
        print('\n'.join(lines), flush=True)


if __name__ == '__main__':
    main()
