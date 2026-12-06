#!/usr/bin/env python3
"""Run an LTspice testbench in ngspice and check it the same way the
LTspice .meas lines do: sample V(Yval)-V(Exp) 15 ns into every 20 ns slot.

usage: run_tb.py <dir> <tb.asc>
"""
import os, re, subprocess, sys

LIB, TB = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
net = subprocess.run([sys.executable, os.path.join(here, "asc2spice.py"), LIB, TB],
                     capture_output=True, text=True, check=True)
if net.stderr:
    sys.stderr.write(net.stderr)
lines, samples, tstop = [], [], None
for l in net.stdout.splitlines():
    s = l.strip().lower()
    if s.startswith(".meas"):
        m = re.search(r"\bat\s+([\d.]+)n", s)
        if m:
            samples.append(float(m.group(1)) * 1e-9)
        continue
    if s.startswith(".tran"):
        p = l.split()
        tstop = p[2]
        l = f".tran 50p {tstop} 0 50p"
    if s == ".end":
        continue
    lines.append(l)
base = os.path.splitext(os.path.basename(TB))[0]
outdat = f"/tmp/{base}.dat"
lines += [".control", "set filetype=ascii", "run",
          f"wrdata {outdat} v(yval) v(exp)", "quit", ".endc", ".end"]
cir = f"/tmp/{base}.cir"
open(cir, "w").write("\n".join(lines) + "\n")
r = subprocess.run(["ngspice", "-b", cir], capture_output=True, text=True)
if not os.path.exists(outdat):
    print(r.stdout[-3000:], r.stderr[-3000:]); sys.exit(1)
rows = []
for l in open(outdat):
    p = l.split()
    if len(p) >= 4:
        rows.append((float(p[0]), float(p[1]), float(p[3])))
def at(t):
    best = min(rows, key=lambda r: abs(r[0] - t))
    return best
tot = 0
for i, t in enumerate(samples):
    _, y, e = at(t)
    err = round(y) - round(e)
    tot += abs(err)
    flag = "" if err == 0 else "   <-- MISMATCH"
    print(f"err{i:02d} @ {t*1e9:6.1f}ns  Yval={round(y):4d}  Exp={round(e):4d}  err={err}{flag}")
print(f"\n{base}: {len(samples)} checks, toterr = {tot}  ->  {'PASS' if tot == 0 else 'FAIL'}")
