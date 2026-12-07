#!/usr/bin/env python3
"""Accuracy check of the VIP performance monitors against perf_reference.py.

Each scenario runs one test with +VIP_PERF_RAW and a VCD dump of the listed
bus interfaces; for every bus the counters printed by the VIP monitor are
compared with the counters recomputed from the waveform.
The suites must have been compiled (scripts/run_full_regression.ps1 does it).

Usage: python scripts/perf_validation.py [--only apb,ahb,axi,amba] [--seeds 12345,1,2]
Results: regression/perfval/summary.txt (one line per bus and run)
"""
import argparse, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'regression', 'perfval')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import perf_reference as pr

# thu vien cua RTL IP Xilinx (giong scripts/run_full_regression.ps1)
XIL = '-L work -L unisim -L axi_infrastructure_v1_1_0 -L axi_register_slice_v2_1_37 -L axi_mmu_v2_1_35 -L generic_baseblocks_v2_1_2 -L fifo_generator_v13_2_15 -L axi_data_fifo_v2_1_37 -L axi_protocol_converter_v2_1_38 -L axi_clock_converter_v2_1_36 -L blk_mem_gen_v8_4_13 -L axi_dwidth_converter_v2_1_38 -L axi_crossbar_v2_1_39 -L axi_apb_bridge_v3_0_22 -L axi_ahblite_bridge_v3_0_32 -L ahblite_axi_bridge_v3_0_30 -L xil_defaultlib'

# suite: (thu muc sim, [(test, top, plusargs, [(scope vcd, proto, key monitor, so byte bus, do rong id)])])
SCEN = {
    'apb': ('apb/sim', [
        ('apb_random_test', 'work.tb_top', '', [('tb_top/apb_if_0', 'apb', 'perf_mon', 4, 0)]),
        ('apb_vip_sanity_test', 'work.tb_top', '', [('tb_top/apb_if_0', 'apb', 'perf_mon', 4, 0)]),
    ]),
    'ahb': ('ahb/sim', [
        ('ahb_active_slave_wait_test', 'tb_top', '', [('tb_top/vif', 'ahb', 'perf_mon', 4, 0)]),
        ('ahb_random_burst_test', 'tb_top', '+VIP_SLAVE_ACTIVE', [('tb_top/vif', 'ahb', 'perf_mon', 4, 0)]),
    ]),
    'axi': ('axi/sim', [
        ('axi_random_test', 'work.tb_top', '', [('tb_top/vif', 'axi', 'perf_mon', 4, 4)]),
        ('axi_random_test', 'work.tb_vip', '+VIP_SLAVE_ACTIVE', [('tb_vip/vif', 'axi', 'perf_mon', 4, 4)]),
        ('axi_vip_outstanding_test', 'work.tb_vip', '', [('tb_vip/vif', 'axi', 'perf_mon', 4, 4)]),
        ('axi_vip_ooo_test', 'work.tb_vip', '', [('tb_vip/vif', 'axi', 'perf_mon', 4, 4)]),
    ]),
    'amba': ('amba/sim', [
        ('amba_soc_perf_test', 'work.amba_soc_tb', '', [
            ('amba_soc_tb/cpu0', 'axi', '.cpu0_env.', 4, 4), ('amba_soc_tb/cpu1', 'axi', '.cpu1_env.', 4, 4),
            ('amba_soc_tb/axi_mem', 'axi', '.axi_mem_env.', 4, 5), ('amba_soc_tb/dma', 'ahb', '.dma_env.', 4, 0),
            ('amba_soc_tb/ahb_mem', 'ahb', '.ahb_mem_env.', 4, 0), ('amba_soc_tb/ahb_m01', 'ahb', '.ahb_m01_env.', 4, 0),
            ('amba_soc_tb/apb_bus', 'apb', '.apb_bus_env.', 4, 0), ('amba_soc_tb/apb_s0', 'apb', '.apb_s0_env.', 4, 0),
            ('amba_soc_tb/apb_s1', 'apb', '.apb_s1_env.', 4, 0)]),
        ('amba_xil_soc_perf_test', 'work.amba_xil_soc_tb', XIL, [
            ('amba_xil_soc_tb/cpu0', 'axi', '.cpu0_env.', 4, 0), ('amba_xil_soc_tb/axi_rs', 'axi', '.axi_rs_env.', 4, 0),
            ('amba_xil_soc_tb/axi_m00', 'axi', '.axi_m00_env.', 4, 0), ('amba_xil_soc_tb/axi_m01', 'axi', '.axi_m01_env.', 4, 0),
            ('amba_xil_soc_tb/axi_mem', 'axi', '.axi_mem_env.', 4, 0), ('amba_xil_soc_tb/ahb_mem', 'ahb', '.ahb_mem_env.', 4, 0),
            ('amba_xil_soc_tb/dma', 'ahb', '.dma_env.', 4, 0), ('amba_xil_soc_tb/dma_axi', 'axi', '.dma_axi_env.', 4, 4),
            ('amba_xil_soc_tb/apb_axi', 'axi', '.apb_axi_env.', 4, 0), ('amba_xil_soc_tb/apb_s0', 'apb', '.apb_s0_env.', 4, 0)]),
    ]),
}


def run(cmd, cwd, log):
    with open(log, 'w', encoding='utf-8', errors='replace') as f:
        return subprocess.run(cmd, cwd=cwd, shell=True, stdout=f, stderr=subprocess.STDOUT).returncode


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default=','.join(SCEN))
    ap.add_argument('--seeds', default='12345')
    ap.add_argument('--extra', default='', help='extra vsim arguments for amba (Xilinx libraries)')
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    lines, bad = [], 0
    for suite in a.only.split(','):
        simdir, scen = SCEN[suite]
        cwd = os.path.join(ROOT, simdir)
        for test, top, plus, buses in scen:
            for seed in a.seeds.split(','):
                tag = '%s_%s_%s%s' % (suite, test, top.split('.')[-1], '_s' + seed)
                vcd = os.path.join(OUT, tag + '.vcd').replace('\\', '/')
                log = os.path.join(OUT, tag + '.log')
                adds = '; '.join('vcd add -r /%s/*' % b[0] for b in buses)
                cmd = ('vsim -c -voptargs="+acc" -sv_seed %s %s +UVM_TESTNAME=%s %s +VIP_PERF_RAW '
                       '-do "vcd file %s; %s; run -all; quit -f"') % (seed, top, test, plus, vcd, adds)
                run(cmd, cwd, log)
                for scope, proto, key, bb, idw in buses:
                    try:
                        rows = pr.monitor_raw(log, key)
                        if len(rows) != 1:
                            raise RuntimeError('%d PERF_RAW lines match %r' % (len(rows), key))
                        name, mon = rows[0]
                        te = mon['_t_end_fs']
                        ch = pr.read_vcd(vcd, scope, pr.SIGS[proto])
                        ref = (pr.ref_apb(ch, bb, te) if proto == 'apb' else
                               pr.ref_ahb(ch, te) if proto == 'ahb' else pr.ref_axi(ch, bb, idw, te))
                        diff = [f for f in pr.FIELDS if mon.get(f) != ref[f]]
                        res = 'MATCH' if not diff else 'DIFF ' + ' '.join(
                            '%s(mon=%s,ref=%s)' % (f, mon.get(f), ref[f]) for f in diff)
                        cnt = 'cycles=%d wr=%d rd=%d bytes=%d' % (ref['cycles'], ref['wr_count'], ref['rd_count'],
                                                                 ref['wr_bytes'] + ref['rd_bytes'])
                    except (SystemExit, RuntimeError) as e:
                        res, cnt = 'ERROR %s' % e, ''
                    bad += not res.startswith('MATCH')
                    line = '%-48s %-22s %-5s %s  %s' % (tag, scope.split('/')[-1], proto, res, cnt)
                    print(line, flush=True)
                    lines.append(line)
                if os.path.exists(vcd): os.remove(vcd)
    with open(os.path.join(OUT, 'summary.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')
    print('%d bus measurements, %d mismatches' % (len(lines), bad))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
