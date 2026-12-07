#!/usr/bin/env python3
"""Independent reference for the VIP performance figures.

Reads a VCD dump of one bus interface (apb_if, ahb_if or axi_if) and computes,
from the definitions of the thesis (section 6.7.1), the same counters as the
VIP performance monitors: cycles, busy, stall, longest stall run, bytes,
transaction counts, latency sum/min/max and maximum outstanding transactions.
Signals are sampled just before each rising clock edge, as a clocking block
with "input #1step" does. The result is compared with the PERF_RAW line that a
monitor prints with +VIP_PERF_RAW.

Usage:
  python scripts/perf_reference.py <vcd> <scope> <apb|ahb|axi> <log> <monitor-name-substring>
          [--bus-bytes N] [--id-width N]
"""
import argparse, re, sys
from collections import defaultdict

FIELDS = ['cycles', 'busy', 'stall', 'max_stall_run', 'wr_bytes', 'rd_bytes', 'wr_count', 'rd_count',
          'wr_lat_sum', 'rd_lat_sum', 'wr_lat_min', 'wr_lat_max', 'rd_lat_min', 'rd_lat_max',
          'max_outstanding']

SIGS = {
    'apb': ['PCLK', 'PRESETn', 'PSEL', 'PENABLE', 'PREADY', 'PWRITE', 'PSTRB'],
    'ahb': ['HCLK', 'HRESETn', 'HREADY', 'HTRANS', 'HSEL', 'HWRITE', 'HSIZE'],
    'axi': ['aclk', 'aresetn', 'awvalid', 'awready', 'awid', 'wvalid', 'wready', 'wstrb', 'wlast',
            'bvalid', 'bready', 'bid', 'arvalid', 'arready', 'arid', 'arsize', 'rvalid', 'rready',
            'rid', 'rlast'],
}


# VCD
TS = [1000]   # don vi thoi gian VCD tinh bang fs (lay tu $timescale)
LOG_UNIT_FS = 1000   # thoi gian trong UVM report in theo ps (time unit cua testbench: 1ns/1ps)
def read_vcd(path, scope, names):
    """Cac thay doi (time, value) cua cac tin hieu can lay trong mot scope. Vector dump
    theo tung bit ("NAME [i]") duoc ghep lai, MSB truoc."""
    want = set(names)
    codes = defaultdict(list)          # code -> [(ten tin hieu, chi so bit hoac None)]
    width = {}
    stack = []
    changes = {n: [] for n in names}
    state = {}
    t = 0
    with open(path, 'r', errors='replace') as f:
        header = True
        for line in f:
            line = line.strip()
            if not line:
                continue
            if header:
                if line.startswith('$scope'):
                    stack.append(line.split()[2])
                elif line.startswith('$upscope'):
                    stack.pop()
                elif line.startswith('$var'):
                    p = line.split()
                    code, name = p[3], p[4]
                    if '/'.join(stack).endswith(scope) and name in want:
                        idx = None
                        if len(p) > 5 and re.fullmatch(r'\[\d+\]', p[5]):
                            idx = int(p[5][1:-1])
                            width[name] = max(width.get(name, 0), idx + 1)
                        codes[code].append((name, idx))
                elif line.startswith('$timescale'):
                    ts = line
                    while '$end' not in ts:
                        ts += ' ' + next(f).strip()
                    m = re.search(r'(\d+)\s*(s|ms|us|ns|ps|fs)', ts)
                    TS[0] = int(m.group(1)) * {'s': 10**15, 'ms': 10**12, 'us': 10**9, 'ns': 10**6,
                                               'ps': 10**3, 'fs': 1}[m.group(2)]
                elif line.startswith('$enddefinitions'):
                    header = False
                    for n, w in width.items():
                        state[n] = ['x'] * w
                continue
            c = line[0]
            if c == '#':
                t = int(line[1:])
                continue
            if c in 'bBrR':
                val, code = line[1:].split()
                val = val.lower()
            elif c in '01xXzZ':
                val, code = c.lower(), line[1:]
            else:
                continue
            for n, idx in codes.get(code, ()):
                if idx is None:
                    changes[n].append((t, val))
                else:
                    st = state[n]
                    st[len(st) - 1 - idx] = val
                    changes[n].append((t, ''.join(st)))
    missing = [n for n in names if not changes[n]]
    if missing:
        sys.exit('signals not found in %s under %s: %s' % (path, scope, missing))
    return changes


class Sampler:
    """Gia tri cua tin hieu ngay truoc thoi diem t (preponed region cua t)."""
    def __init__(self, ch):
        self.ch, self.i, self.v = ch, 0, 'x'

    def at(self, t):
        while self.i < len(self.ch) and self.ch[self.i][0] < t:
            self.v = self.ch[self.i][1]
            self.i += 1
        return self.v


def is1(v):          # scalar === 1'b1
    return v == '1'


def bits(v, n):      # vector dang chuoi n bit, LSB o cuoi (giu x/z)
    return v.rjust(n, '0' if v[0] in '01' else v[0])[-n:]


def to_int(v):       # doi sang 2 trang thai (x/z -> 0), giong khi gan vao bit
    return int(''.join(c if c in '01' else '0' for c in v), 2)


def rising_edges(clk, t_end=None):
    """Cac canh len truoc khi het run phase (t_end, tinh bang fs): canh roi
    dung thoi diem run phase ket thuc thi monitor khong thay."""
    prev = 'x'
    for t, v in clk:
        if v == '1' and prev == '0':
            if t_end is not None and t * TS[0] >= t_end:
                return
            yield t
        prev = v


# tham chieu
class Stats:
    def __init__(self):
        self.d = dict.fromkeys(FIELDS, 0)
        self.wr_min = self.rd_min = None
        self.run = 0

    def tick(self, busy, stall):
        self.d['cycles'] += 1
        if busy: self.d['busy'] += 1
        if stall:
            self.d['stall'] += 1
            self.run += 1
            self.d['max_stall_run'] = max(self.d['max_stall_run'], self.run)
        else:
            self.run = 0

    def lat(self, wr, n):
        k = 'wr' if wr else 'rd'
        self.d[k + '_count'] += 1
        self.d[k + '_lat_sum'] += n
        self.d[k + '_lat_max'] = max(self.d[k + '_lat_max'], n)
        m = getattr(self, k + '_min')
        setattr(self, k + '_min', n if m is None else min(m, n))

    def out(self, n):
        self.d['max_outstanding'] = max(self.d['max_outstanding'], n)

    def result(self):
        self.d['wr_lat_min'] = self.wr_min or 0
        self.d['rd_lat_min'] = self.rd_min or 0
        return self.d


def ref_apb(ch, bus_bytes, t_end=None):
    s = {n: Sampler(ch[n]) for n in ch}
    st, cyc, setup = Stats(), 0, 0
    started = False
    for t in rising_edges(ch['PCLK'], t_end):
        rst = s['PRESETn'].at(t)
        if not started:
            if is1(rst): started = True   # canh dau tien sau khi nha reset
            else: continue
        cyc += 1
        if not is1(rst): continue
        sel, en, rdy = is1(s['PSEL'].at(t)), is1(s['PENABLE'].at(t)), is1(s['PREADY'].at(t))
        if sel and not en: setup = cyc
        if sel and en and rdy:
            wr = is1(s['PWRITE'].at(t))
            nb = 0
            if wr:
                b = bits(s['PSTRB'].at(t), bus_bytes)
                nb = sum(1 for c in b if c == '1')
            st.lat(wr, cyc - setup)
            k = 'wr_bytes' if wr else 'rd_bytes'
            st.d[k] += nb if nb > 0 else bus_bytes
        st.tick(sel, sel and en and not rdy)
        st.out(1 if sel else 0)
    return st.result()


def ref_ahb(ch, t_end=None):
    s = {n: Sampler(ch[n]) for n in ch}
    st, cyc = Stats(), 0
    dp_valid, dp_wr, dp_size, dp_cyc = False, False, 0, 0
    started = False
    for t in rising_edges(ch['HCLK'], t_end):
        rst = s['HRESETn'].at(t)
        if not started:
            if is1(rst): started = True
            else: continue
        cyc += 1
        if not is1(rst):
            dp_valid = False
            continue
        busy = stall = False
        if is1(s['HREADY'].at(t)):
            if dp_valid:
                st.lat(dp_wr, cyc - dp_cyc)
                st.d['wr_bytes' if dp_wr else 'rd_bytes'] += 1 << dp_size
                busy = True
            htrans = s['HTRANS'].at(t)
            hsel = s['HSEL'].at(t)
            dp_valid = bits(htrans, 2) in ('10', '11') and hsel != '0'
            dp_wr = to_int(s['HWRITE'].at(t)) == 1
            dp_size = to_int(s['HSIZE'].at(t)) & 7
            dp_cyc = cyc
        else:
            stall = dp_valid
        st.tick(busy, stall)
        st.out(1 if dp_valid else 0)
    return st.result()


def ref_axi(ch, bus_bytes, id_width, t_end=None):
    s = {n: Sampler(ch[n]) for n in ch}
    st = Stats()
    idm = (1 << id_width) - 1
    wr_q, rd_q, early = [], [], []
    cyc = 0
    started = False
    for t in rising_edges(ch['aclk'], t_end):
        v = {n: s[n].at(t) for n in s}
        rst = v['aresetn']
        if not started:
            if is1(rst): started = True
            else: continue
        cyc += 1
        if not is1(rst):
            wr_q.clear(); rd_q.clear(); early.clear()
            continue
        hs = lambda c: is1(v[c + 'valid']) and is1(v[c + 'ready'])
        if hs('aw'):
            e = dict(id=to_int(v['awid']) & idm, t=cyc, wl=False, twl=0)
            if early:
                e['wl'], e['twl'] = True, early.pop(0)
            wr_q.append(e)
            st.out(len(wr_q) + len(rd_q))
        if hs('w'):
            b = bits(v['wstrb'], bus_bytes)
            st.d['wr_bytes'] += sum(1 for c in b if c == '1')
            if is1(v['wlast']):
                for e in wr_q:
                    if not e['wl']:
                        e['wl'], e['twl'] = True, cyc
                        break
                else:
                    early.append(cyc)
        if hs('b'):
            bid, k = to_int(v['bid']) & idm, None
            for i, e in enumerate(wr_q):
                if not e['wl']: continue
                if e['id'] == bid: k = i; break
                if k is None: k = i
            if k is not None:
                st.lat(True, cyc - wr_q[k]['t'])
                del wr_q[k]
        if hs('ar'):
            bb = min(1 << (to_int(v['arsize']) & 7), bus_bytes)
            rd_q.append(dict(id=to_int(v['arid']) & idm, t=cyc, bb=bb))
            st.out(len(wr_q) + len(rd_q))
        if hs('r'):
            rid, k = to_int(v['rid']) & idm, None
            for i, e in enumerate(rd_q):
                if e['id'] == rid: k = i; break
                if k is None: k = i
            if k is not None:
                st.d['rd_bytes'] += rd_q[k]['bb']
                if is1(v['rlast']):
                    st.lat(False, cyc - rd_q[k]['t'])
                    del rd_q[k]
        busy = hs('w') or hs('r')
        stall = any(is1(v[c + 'valid']) and not is1(v[c + 'ready']) for c in ('aw', 'w', 'b', 'ar', 'r'))
        st.tick(busy, stall)
    return st.result()


def monitor_raw(log, key):
    rows = []
    for line in open(log, errors='replace'):
        m = re.search(r'@ (\d+): \S+ \[PERF_RAW\] PERF_RAW (\S+) (cycles=.*)$', line)
        if m and key in m.group(2):
            d = dict((a, int(b)) for a, b in re.findall(r'(\w+)=(\d+)', m.group(3)))
            d['_t_end_fs'] = int(m.group(1)) * LOG_UNIT_FS
            rows.append((m.group(2), d))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('vcd'); ap.add_argument('scope'); ap.add_argument('proto')
    ap.add_argument('log'); ap.add_argument('monitor')
    ap.add_argument('--bus-bytes', type=int, default=4)
    ap.add_argument('--id-width', type=int, default=4)
    a = ap.parse_args()
    rows = monitor_raw(a.log, a.monitor)
    if len(rows) != 1:
        sys.exit('expected one PERF_RAW line matching %r, found %d' % (a.monitor, len(rows)))
    name, mon = rows[0]
    te = mon['_t_end_fs']
    ch = read_vcd(a.vcd, a.scope, SIGS[a.proto])
    if a.proto == 'apb': ref = ref_apb(ch, a.bus_bytes, te)
    elif a.proto == 'ahb': ref = ref_ahb(ch, te)
    else: ref = ref_axi(ch, a.bus_bytes, a.id_width, te)
    diff = [f for f in FIELDS if mon.get(f) != ref[f]]
    print('%s %s' % (name, 'MATCH' if not diff else 'DIFF ' + ' '.join(
        '%s(mon=%s ref=%s)' % (f, mon.get(f), ref[f]) for f in diff)))
    print('  ' + ' '.join('%s=%s' % (f, ref[f]) for f in FIELDS))
    sys.exit(1 if diff else 0)


if __name__ == '__main__':
    main()
