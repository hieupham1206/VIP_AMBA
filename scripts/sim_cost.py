#!/usr/bin/env python3
"""Simulation cost of the parts of each VIP.

Runs the stress test of every VIP (master and slave of the VIP on the bus,
no RTL) with the whole environment and with one part left out at a time, and
reads the simulation CPU time reported by Questa (simstats, elaboration not
included). Two libraries are compiled with the same options, work_cost and
work_nosva, where SVA is removed (+define+VIP_NO_SVA); the other parts are
turned off with +VIP_NO_CHECKER, +VIP_NO_SCOREBOARD, +VIP_NO_COVERAGE and
+VIP_NO_PERF. Each configuration runs --reps times, the configurations taking
turns, and the median is kept.

Usage: python scripts/sim_cost.py [--only apb,ahb,axi] [--reps 5]
Results: regression/simcost/summary.txt
"""
import argparse, os, re, statistics, subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'regression', 'simcost')

INC_APB = ('+incdir+../sv +incdir+../sv/master +incdir+../sv/slave +incdir+../sv/seq_lib +incdir+../sv/checks '
           '+incdir+../sv/coverage +incdir+../sv/scoreboard +incdir+../sv/env +incdir+../tests')
# Ca hai thu vien deu compile o day voi cung option (khong code coverage);
# work_nosva chi khac o +define+VIP_NO_SVA.
VIP = {
    'apb': dict(dir='apb/sim', top='tb_top', test='apb_stress_test', plus='+VIP_SLAVE_ACTIVE +APB_NUM_TRANS=20000',
                compile=['vlib {lib}',
                         'vlog -sv -mfcu +acc %s +define+UVM_NO_DPI {d} -work {lib} '
                         '../sv/apb_pkg.sv ../tb/apb_slave_buggy.sv ../tb/apb_slave_mem.sv ../tb/tb_top.sv' % INC_APB]),
    'ahb': dict(dir='ahb/sim', top='tb_top', test='ahb_stress_test', plus='+VIP_SLAVE_ACTIVE +AHB_NUM_TRANS=4000',
                compile=['vlib {lib}',
                         'vlog -sv -timescale 1ns/1ps -work {lib} {d} +incdir+../sv ../sv/ahb_if.sv ../sv/ahb_pkg.sv',
                         'vlog -sv -timescale 1ns/1ps -work {lib} ../rtl/ahb_slave_buggy.sv ../rtl/ahb_slave_mem.sv',
                         'vlog -sv -timescale 1ns/1ps -work {lib} {d} +incdir+../tb +incdir+../tests '
                         '+incdir+../sv ../tb/tb_top.sv']),
    'axi': dict(dir='axi/sim', top='tb_vip', test='axi_stress_test', plus='+VIP_SLAVE_ACTIVE +AXI_NUM_TRANS=3000',
                compile=['vlib {lib}',
                         'vlog -work {lib} {d} -f filelist.f -L mtiUvm -timescale 1ns/1ps',
                         'vlog -work {lib} {d} -f filelist_vip.f -L mtiUvm -timescale 1ns/1ps']),
}
LIBS = [('work_cost', ''), ('work_nosva', '+define+VIP_NO_SVA')]
CONFIGS = [
    ('full', 'work_cost', ''),
    ('no SVA', 'work_nosva', ''),
    ('no checker', 'work_cost', '+VIP_NO_CHECKER'),
    ('no scoreboard', 'work_cost', '+VIP_NO_SCOREBOARD'),
    ('no coverage', 'work_cost', '+VIP_NO_COVERAGE'),
    ('no perf monitor', 'work_cost', '+VIP_NO_PERF'),
    ('agents only', 'work_nosva', '+VIP_NO_CHECKER +VIP_NO_SCOREBOARD +VIP_NO_COVERAGE +VIP_NO_PERF'),
]


def sh(cmd, cwd):
    r = subprocess.run(cmd, cwd=cwd, shell=True, capture_output=True, text=True, errors='replace')
    return r.stdout + r.stderr


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default='apb,ahb,axi')
    ap.add_argument('--reps', type=int, default=5)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    lines = []
    for v in a.only.split(','):
        cfg = VIP[v]
        cwd = os.path.join(ROOT, cfg['dir'])
        for lib, d in LIBS:
            for c in cfg['compile']:
                c = c.format(lib=lib, d=d)
                out = sh(c, cwd)
                if re.search(r'\*\* Error', out):
                    raise SystemExit('compile failed in %s: %s' % (cwd, c))
        # Cac cau hinh chay luan phien trong moi lan lap, nen neu may bi cham
        # mot luc thi moi cau hinh deu chiu nhu nhau chu khong rieng mot cai.
        cpu = {name: [] for name, _, _ in CONFIGS}
        simt = {}
        for r in range(a.reps):
            for name, lib, plus in CONFIGS:
                out = sh('vsim -c -onfinish stop %s.%s +UVM_TESTNAME=%s %s %s -do "run -all; simstats; quit -f"'
                         % (lib, cfg['top'], cfg['test'], cfg['plus'], plus), cwd)
                with open(os.path.join(OUT, '%s_%s_%d.log' % (v, name.replace(' ', '_'), r)), 'w',
                          encoding='utf-8') as f:
                    f.write(out)
                m = re.search(r'\{\{cpu time\} ([\d.]+)\}', out)
                ok = re.search(r'UVM_ERROR :\s*0\b', out) and re.search(r'UVM_FATAL :\s*0\b', out)
                t = re.search(r'Time: (\d+) ns', out)
                if not (m and ok):
                    raise SystemExit('run failed: %s %s (see %s)' % (v, name, OUT))
                cpu[name].append(float(m.group(1)))
                simt[name] = int(t.group(1)) if t else None
        base = None
        for name, _, _ in CONFIGS:
            med = statistics.median(cpu[name])
            if base is None: base = med
            line = '%-4s %-16s cpu %7.2f s (runs %s)  %5.1f%% of full  sim time %s ns' % (
                v, name, med, '/'.join('%.2f' % x for x in cpu[name]), 100.0 * med / base, simt[name])
            print(line, flush=True)
            lines.append(line)
    with open(os.path.join(OUT, 'summary.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')


if __name__ == '__main__':
    main()
