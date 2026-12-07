"""Chen loi vao RTL cua ben thu ba.

Moi loi la mot thay doi tai mot diem trong thiet ke da duoc kiem chung trong rtl_demo
(mot toan tu, mot phu dinh, mot hang so hoac mot dieu kien). Voi moi loi,
RTL da sua duoc compile vao ban sao work library cua bo test, roi chay lan luot
cac test sach cua bo do (khong co loi mong doi) cho toi khi co test fail.
Report ghi test bi fail va thanh phan cua VIP da bao loi:
protocol checker, SVA, rule timeout, scoreboard hoac buoc doc lai kiem tra
cua register sequence.

Chay sau khi regression da build xong thu vien cua cac bo test:
  python scripts/fault_injection.py [--jobs 2] [--only F01,F07]
Ket qua: regression/fault_injection/results.csv va summary.txt
"""
import argparse, csv, os, re, shutil, subprocess, time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIM = os.path.join(ROOT, 'rtl_demo', 'sim')
OUT = os.path.join(ROOT, 'regression', 'fault_injection')
TIMEOUT_S = 600
QUESTA = os.environ.get('QUESTA_HOME') or os.path.dirname(os.path.dirname(shutil.which('vsim') or ''))
UVM_DPI = os.path.join(QUESTA, 'uvm-1.1d', 'win64', 'uvm_dpi').replace(os.sep, '/')

# bo test, top, option vlog cua buoc RTL, cac file RTL khac cua buoc do
# (compile lai nguyen ban), cac test sach; extra: bo test khac dung cung RTL
DESIGNS = {
    'axil_ram': dict(
        suite='axil_ram_forencich', top='tb_axil_ram', dpi=True, vlog='-sv -timescale 1ns/1ps', others=[],
        tests=['axil_ram_basic_test', 'axil_ram_random_test', 'axil_ram_strobe_test',
               'axil_ram_vip_rand_test', 'axil_ram_vip_stress_test']),
    'axi_ram': dict(
        suite='axi_ram_forencich', top='tb_axi_ram', vlog='-sv -timescale 1ns/1ps', others=[],
        tests=['axi_ram_basic_test', 'axi_ram_burst_test', 'axi_ram_wstrb_test',
               'axi_ram_pipelined_stress_test', 'axi_ram_random_test', 'axi_ram_stress_test',
               'axi_ram_vip_rand_test']),
    'axi_register': dict(
        suite='axi_register_forencich', top='tb_axi_register', dpi=True, vlog='-sv -timescale 1ns/1ps',
        others=['rtl_demo/axi_register_forencich/axi_register.v', 'rtl_demo/axi_ram_forencich/axi_ram.v',
                'rtl_demo/axi_register_forencich/axi_register_wr.v',
                'rtl_demo/axi_register_forencich/axi_register_rd.v'],
        tests=['axi_register_basic_test', 'axi_register_burst_test', 'axi_register_stress_test',
               'axi_register_burst_stress_test', 'axi_register_vip_rand_test']),
    'axil2apb': dict(
        suite='axi_to_apb_zipcpu', top='tb_axi_to_apb', vlog='-sv -timescale 1ns/1ps',
        others=['rtl_demo/axi_to_apb_zipcpu/skidbuffer.v', 'rtl_demo/apb_gpio_roalogic/apb_gpio.sv'],
        tests=['axi_to_apb_basic_test', 'axi_to_apb_stress_test', 'axi_to_apb_random_test',
               'axi_to_apb_pipelined_test', 'axi_to_apb_sys_test']),
    'ahb_apb_shalan': dict(
        suite='ahb_to_apb_shalan', top='tb_ahb_to_apb',
        vlog='-sv -timescale 1ns/1ps +incdir+rtl_demo/ahb_to_apb_shalan +incdir+rtl_demo/ahb_to_apb_shalan/include',
        others=[], tests=['ahb_to_apb_basic_test', 'ahb_to_apb_pipelined_test', 'ahb_to_apb_random_test']),
    'apb_gpio': dict(
        suite='apb_gpio_roalogic', top='tb_apb_gpio', vlog='-sv -mfcu +acc', others=[],
        tests=['apb_gpio_basic_test', 'apb_gpio_sparse_test', 'apb_gpio_random_test',
               'apb_gpio_registers_test', 'apb_gpio_ral_test'],
        # GPIO la mot trong hai slave cua bus APB (apb_mux cua Roa Logic)
        extra=[dict(suite='apb_mux_roalogic', top='tb_apb_mux',
                    tests=['apb_mux_basic_test', 'apb_mux_multi_slave_test'])]),
}

# id, thiet ke, file, dong, doan goc (duy nhat tren dong), doan co loi, tac dong
FAULTS = [
    ('F01', 'axil_ram', 'rtl_demo/axil_ram_forencich/axil_ram.v', 118,
     's_axil_bvalid_reg && !s_axil_bready', 's_axil_bvalid_reg && s_axil_bready',
     'BVALID is dropped while BREADY is low'),
    ('F02', 'axil_ram', 'rtl_demo/axil_ram_forencich/axil_ram.v', 135,
     'mem_wr_en && s_axil_wstrb[i]', 'mem_wr_en || s_axil_wstrb[i]',
     'WSTRB ignored: every byte of the word is written'),
    ('F03', 'axil_ram', 'rtl_demo/axil_ram_forencich/axil_ram.v', 155,
     "s_axil_rvalid_next = 1'b1", "s_axil_rvalid_next = 1'b0",
     'a read is accepted but never answered'),
    ('F04', 'axil_ram', 'rtl_demo/axil_ram_forencich/axil_ram.v', 143,
     "s_axil_bvalid_reg <= 1'b0", "s_axil_bvalid_reg <= 1'b1",
     'BVALID high during reset'),
    ('F05', 'axi_ram', 'rtl_demo/axi_ram_forencich/axi_ram.v', 218,
     'write_addr_reg + (1 << write_size_reg)', 'write_addr_reg - (1 << write_size_reg)',
     'INCR write burst addresses decrease'),
    ('F06', 'axi_ram', 'rtl_demo/axi_ram_forencich/axi_ram.v', 319,
     'read_count_reg == 0', 'read_count_reg != 0',
     'RLAST on the wrong beat of a read burst'),
    ('F07', 'axi_ram', 'rtl_demo/axi_ram_forencich/axi_ram.v', 266,
     'mem_wr_en & s_axi_wstrb[i]', 'mem_wr_en | s_axi_wstrb[i]',
     'WSTRB ignored: disabled byte lanes are written'),
    ('F08', 'axi_ram', 'rtl_demo/axi_ram_forencich/axi_ram.v', 239,
     's_axi_bready || !s_axi_bvalid', 's_axi_bready || s_axi_bvalid',
     'a new B response overwrites the pending one while BREADY is low'),
    ('F09', 'axi_register', 'rtl_demo/axi_register_forencich/axi_register_wr.v', 654,
     'else if (s_axi_bready)', 'else if (!(s_axi_bready))',
     'B output register updated while BREADY is low'),
    ('F10', 'axi_register', 'rtl_demo/axi_register_forencich/axi_register_rd.v', 413,
     "store_axi_r_temp_to_output = 1'b1", "store_axi_r_temp_to_output = 1'b0",
     'the R beat held in the skid register is lost under back-pressure'),
    ('F11', 'axil2apb', 'rtl_demo/axi_to_apb_zipcpu/axil2apb.v', 400,
     "{ apb_error, 1'b0 }", "{ apb_error, 1'b1 }",
     'write response OKAY becomes EXOKAY'),
    ('F12', 'axil2apb', 'rtl_demo/axi_to_apb_zipcpu/axil2apb.v', 246,
     'if (wskd_valid)', 'if (!(wskd_valid))',
     'PWDATA is not loaded from the write data'),
    ('F13', 'axil2apb', 'rtl_demo/axi_to_apb_zipcpu/axil2apb.v', 117,
     'C_AXI_ADDR_WIDTH-AXILLSB + 3', 'C_AXI_ADDR_WIDTH-AXILLSB - 3',
     'address buffer too narrow: the upper PADDR bits are undriven'),
    ('F14', 'axil2apb', 'rtl_demo/axi_to_apb_zipcpu/axil2apb.v', 154,
     '!awskd_valid || !wskd_valid', '!awskd_valid && !wskd_valid',
     'a write starts when only AW or only W has arrived'),
    ('F15', 'ahb_apb_shalan', 'rtl_demo/ahb_to_apb_shalan/AHB_APB_BRIDGE.v', 81,
     'if(!PREADY)', 'if(PREADY)',
     'ACCESS ends while PREADY is low'),
    ('F16', 'ahb_apb_shalan', 'rtl_demo/ahb_to_apb_shalan/AHB_APB_BRIDGE.v', 102,
     "HREADY_next = 1'b0", "HREADY_next = 1'b1",
     'HREADYOUT high in SETUP: the AHB transfer ends before the APB transfer'),
    ('F17', 'ahb_apb_shalan', 'rtl_demo/ahb_to_apb_shalan/AHB_APB_BRIDGE.v', 132,
     '(nstate == ST_ACCESS)', '(nstate != ST_ACCESS)',
     'PENABLE asserted outside ACCESS'),
    ('F18', 'apb_gpio', 'rtl_demo/apb_gpio_roalogic/apb_gpio.sv', 177,
     'is_write() & (PADDR == address)', 'is_write() | (PADDR == address)',
     'one write updates every register'),
    ('F19', 'apb_gpio', 'rtl_demo/apb_gpio_roalogic/apb_gpio.sv', 171,
     'PSEL & PENABLE & PWRITE', 'PSEL & PENABLE | PWRITE',
     'writes to another slave of the bus also update the GPIO'),
    ('F20', 'apb_gpio', 'rtl_demo/apb_gpio_roalogic/apb_gpio.sv', 191,
     'orig_val[n*8 +: 8] & ~PWDATA[n*8 +: 8]', 'orig_val[n*8 +: 8] | ~PWDATA[n*8 +: 8]',
     'write-1-to-clear of the trigger status sets bits instead'),
]


def sh(cmd, cwd, timeout=None, log=None):
    try:
        r = subprocess.run(cmd, cwd=cwd, shell=True, capture_output=True, text=True,
                           timeout=timeout, errors='replace')
        out = r.stdout + r.stderr
        if log:
            with open(log, 'w', encoding='utf-8') as f: f.write(out)
        return r.returncode, out
    except subprocess.TimeoutExpired:
        return None, ''


IDS = re.compile(r'^# (UVM_ERROR|UVM_FATAL) .*?@ \d+: (\S+) \[([^\]]+)\](?: \[([A-Za-z0-9_]+)\])?', re.M)
# tom tat cuoi test chi lap lai cac loi da bao
SUMMARY_IDS = ('apb_protocol_checker', 'ahb_protocol_checker', 'axi_protocol_checker',
               'apb_scoreboard', 'ahb_scoreboard', 'axi_scoreboard', 'SCB_REPORT')


def classify(log_text):
    """Thanh phan nao cua VIP bao fail, va cac ID rule/report."""
    cats, rules = set(), set()
    for m in IDS.finditer(log_text):
        sev, rid, rule = m.group(1), m.group(3), m.group(4)
        if rid in SUMMARY_IDS:
            continue
        if rid.endswith('_SVA'):
            cats.add('SVA'); rules.add(rule or rid)
        elif rid.endswith('PROTOCOL_CHECK'):
            r = rule or rid
            cats.add('timeout' if 'TIMEOUT' in r else 'checker'); rules.add(r)
        elif 'SCB' in rid or rid.startswith('AMBA_SYS'):
            cats.add('scoreboard'); rules.add(rule or rid)
        elif sev == 'UVM_FATAL' and rid in ('WATCHDOG', 'TIMEOUT'):
            cats.add('timeout'); rules.add(rid)
        else:
            cats.add('read-back'); rules.add(rid)
    return cats, rules


def failed(log_text):
    m1 = re.search(r'UVM_ERROR :\s*(\d+)', log_text)
    m2 = re.search(r'UVM_FATAL :\s*(\d+)', log_text)
    if not m1 or not m2: return True
    return int(m1.group(1)) > 0 or int(m2.group(1)) > 0


def suites(cfg):
    return [('', cfg)] + [('x%d' % k, dict(cfg, **x)) for k, x in enumerate(cfg.get('extra', []), 1)]


def prepare_workspace(name):
    ws = os.path.join(OUT, 'ws', name)
    if os.path.isdir(ws): shutil.rmtree(ws)
    for sub, sc in suites(DESIGNS[name]):
        src, dst = os.path.join(SIM, sc['suite']), os.path.join(ws, sub)
        shutil.copytree(os.path.join(src, 'work'), os.path.join(dst, 'work'))
        if os.path.exists(os.path.join(src, 'modelsim.ini')): shutil.copy(os.path.join(src, 'modelsim.ini'), dst)
    os.makedirs(os.path.join(ws, 'logs'), exist_ok=True)
    os.makedirs(os.path.join(ws, 'rtl'), exist_ok=True)
    return ws


def compile_rtl(name, ws, edited):
    for sub, sc in suites(DESIGNS[name]):
        files = [edited] + [os.path.join(ROOT, f) for f in sc['others']
                            if os.path.basename(f) != os.path.basename(edited)]
        vlog = sc['vlog'].replace('+incdir+', '+incdir+' + ROOT + os.sep)
        d = os.path.join(ws, sub)
        rc, out = sh('vlog %s -work work %s' % (vlog, ' '.join('"%s"' % f for f in files)), d)
        if rc != 0 or re.search(r'\*\* Error', out): return False, out
        rc, out = sh('vopt +acc=npr %s -o fi_opt' % sc['top'], d)
        if rc != 0 or re.search(r'\*\* Error', out): return False, out
    return True, ''


def run_tests(name, ws, tag):
    for sub, sc in suites(DESIGNS[name]):
        for t in sc['tests']:
            log = os.path.join(ws, 'logs', '%s_%s.log' % (tag, t))
            dpi = ('-sv_lib ' + UVM_DPI) if sc.get('dpi') else ''
            rc, out = sh('vsim -c %s fi_opt +UVM_TESTNAME=%s -do "run -all; quit -f"' % (dpi, t),
                         os.path.join(ws, sub), timeout=TIMEOUT_S, log=log)
            if rc is None:
                return t, {'timeout'}, {'SIM_HANG'}
            if failed(out):
                cats, rules = classify(out)
                return t, cats or {'other'}, rules
            os.remove(log)
    return None, set(), set()


def run_design(name, faults):
    ws = prepare_workspace(name)
    rows = []
    for fid, _, f, line, old, new, effect in faults:
        src = open(os.path.join(ROOT, f), encoding='utf-8', errors='replace').read().split('\n')
        if src[line - 1].count(old) != 1:
            rows.append(dict(id=fid, design=name, file=os.path.basename(f), line=line, old=old, new=new,
                             effect=effect, detected='EDIT_NOT_FOUND', test='', by='', rules=''))
            continue
        src[line - 1] = src[line - 1].replace(old, new)
        edited = os.path.join(ws, 'rtl', os.path.basename(f))
        open(edited, 'w', encoding='utf-8').write('\n'.join(src))
        ok, out = compile_rtl(name, ws, edited)
        if not ok:
            t, cats, rules = 'compile', {'other'}, set()
        else:
            t, cats, rules = run_tests(name, ws, fid)
        rows.append(dict(id=fid, design=name, file=os.path.basename(f), line=line, old=old, new=new,
                         effect=effect, detected='yes' if t else 'no', test=t or '',
                         by=' '.join(sorted(cats)), rules=' '.join(sorted(rules))))
        print('%s %s %s %s' % (fid, rows[-1]['detected'], t or '', ' '.join(sorted(rules))), flush=True)
    shutil.rmtree(os.path.join(ws, 'work'), ignore_errors=True)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--jobs', type=int, default=2)
    ap.add_argument('--only', default='', help='comma-separated fault ids')
    a = ap.parse_args()
    sel = [f for f in FAULTS if not a.only or f[0] in a.only.split(',')]
    by_design = {}
    for f in sel: by_design.setdefault(f[1], []).append(f)
    os.makedirs(OUT, exist_ok=True)
    with ThreadPoolExecutor(a.jobs) as ex:
        res = list(ex.map(lambda kv: run_design(*kv), by_design.items()))
    rows = sorted([r for rs in res for r in rs], key=lambda r: r['id'])
    with open(os.path.join(OUT, 'results.csv'), 'w', newline='', encoding='utf-8') as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        w.writeheader()
        for r in rows: w.writerow(r)
    n = sum(r['detected'] == 'yes' for r in rows)
    txt = '%d faults, %d detected\n' % (len(rows), n)
    for c in ('checker', 'SVA', 'timeout', 'scoreboard', 'read-back'):
        txt += '  %-10s %d\n' % (c, sum(c in r['by'].split() for r in rows))
    open(os.path.join(OUT, 'summary.txt'), 'w', encoding='utf-8').write(txt)
    print(txt)


if __name__ == '__main__':
    main()
