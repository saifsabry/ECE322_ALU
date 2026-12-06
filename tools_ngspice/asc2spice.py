#!/usr/bin/env python3
"""Convert an LTspice .asc testbench (and its hierarchy of .asc/.asy blocks)
into a flat-file SPICE netlist with .subckt definitions, for ngspice.

usage: asc2spice.py <dir> <top.asc>  > out.cir
"""
import os, re, sys
from collections import defaultdict

LIB = sys.argv[1]
TOP = sys.argv[2]

# built-in LTspice primitive pin offsets (symbol frame)
PRIM = {
    "nmos4":   [("D", 48, 0), ("G", 0, 80), ("S", 48, 96), ("B", 48, 48)],
    "pmos4":   [("D", 48, 0), ("G", 0, 80), ("S", 48, 96), ("B", 48, 48)],
    "voltage": [("P", 0, 16), ("N", 0, 96)],
    "bv":      [("P", 0, 16), ("N", 0, 96)],
    "cap":     [("A", 16, 0), ("B", 16, 64)],
    "res":     [("A", 16, 16), ("B", 16, 96)],
}


def xform(rot, x, y):
    if rot == "R0":   return x, y
    if rot == "R90":  return -y, x
    if rot == "R180": return -x, -y
    if rot == "R270": return y, -x
    if rot == "M0":   return -x, y
    if rot == "M90":  return -y, -x
    if rot == "M180": return x, -y
    if rot == "M270": return y, x
    raise ValueError(rot)


def read(path):
    with open(path, "rb") as f:
        d = f.read()
    if d[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return d.decode("utf-16")
    return d.decode("latin-1")


def asy_pins(name):
    txt = read(os.path.join(LIB, name + ".asy"))
    pins, cur = [], None
    for line in txt.splitlines():
        p = line.split()
        if not p:
            continue
        if p[0] == "PIN":
            cur = {"x": int(p[1]), "y": int(p[2])}
            pins.append(cur)
        elif p[0] == "PINATTR" and cur is not None:
            if p[1] == "PinName":
                cur["name"] = p[2]
            elif p[1] == "SpiceOrder":
                cur["order"] = int(p[2])
    pins.sort(key=lambda q: q.get("order", 0))
    return pins


class UF:
    def __init__(self): self.p = {}
    def f(self, a):
        self.p.setdefault(a, a)
        while self.p[a] != a:
            self.p[a] = self.p[self.p[a]]
            a = self.p[a]
        return a
    def u(self, a, b): self.p[self.f(a)] = self.f(b)


def on_seg(pt, a, b):
    (x, y), (x1, y1), (x2, y2) = pt, a, b
    if x1 == x2 == x and min(y1, y2) <= y <= max(y1, y2): return True
    if y1 == y2 == y and min(x1, x2) <= x <= max(x1, x2): return True
    return False


def parse_asc(name):
    txt = read(os.path.join(LIB, name + ".asc"))
    wires, flags, iopins, syms, directives = [], [], set(), [], []
    cur = None
    for line in txt.splitlines():
        p = line.split()
        if not p:
            continue
        if p[0] == "WIRE":
            wires.append(((int(p[1]), int(p[2])), (int(p[3]), int(p[4]))))
        elif p[0] == "FLAG":
            flags.append(((int(p[1]), int(p[2])), p[3]))
        elif p[0] == "IOPIN":
            iopins.add((int(p[1]), int(p[2])))
        elif p[0] == "SYMBOL":
            cur = {"sym": p[1].split("\\")[-1], "x": int(p[2]), "y": int(p[3]),
                   "rot": p[4], "attr": {}}
            syms.append(cur)
        elif p[0] == "SYMATTR" and cur is not None:
            cur["attr"][p[1]] = line.split(None, 2)[2] if len(p) > 2 else ""
        elif p[0] == "TEXT":
            m = re.search(r"\s!(.*)$", line)
            if m:
                directives += m.group(1).split("\\n")
    return wires, flags, iopins, syms, directives


def netlist(name, is_top, out, done):
    wires, flags, iopins, syms, directives = parse_asc(name)
    uf = UF()
    pts = []
    for a, b in wires:
        uf.u(a, b); pts += [a, b]
    # instance pins
    inst = []
    for s in syms:
        if s["sym"] in PRIM:
            plist = [(n, dx, dy) for n, dx, dy in PRIM[s["sym"]]]
        else:
            plist = [(q["name"], q["x"], q["y"]) for q in asy_pins(s["sym"])]
        pp = []
        for n, dx, dy in plist:
            rx, ry = xform(s["rot"], dx, dy)
            pt = (s["x"] + rx, s["y"] + ry)
            pp.append((n, pt)); pts.append(pt); uf.f(pt)
        inst.append((s, pp))
    for pt, _ in flags:
        pts.append(pt); uf.f(pt)
    # T-junctions: any point lying on a wire segment joins it
    for pt in set(pts):
        for a, b in wires:
            if on_seg(pt, a, b):
                uf.u(pt, a)
    # net names
    names = {}
    for pt, n in flags:
        r = uf.f(pt)
        nn = "0" if n in ("0",) else n
        if r in names and names[r] != nn:
            sys.stderr.write(f"[{name}] net has two labels: {names[r]} / {nn}\n")
        names.setdefault(r, nn)
    auto = [0]
    def net(pt):
        r = uf.f(pt)
        if r not in names:
            auto[0] += 1
            names[r] = f"N{auto[0]:03d}"
        return names[r]

    # child subckts first
    for s, _ in inst:
        if s["sym"] not in PRIM and s["sym"] not in done:
            done.add(s["sym"])
            netlist(s["sym"], False, out, done)

    body = []
    for s, pp in inst:
        nm = s["attr"].get("InstName", "X?")
        nets = {n: net(pt) for n, pt in pp}
        t = s["sym"]
        if t in ("nmos4", "pmos4"):
            model = s["attr"].get("Value", "NMOS" if t == "nmos4" else "PMOS")
            body.append(f"M{nm} {nets['D']} {nets['G']} {nets['S']} {nets['B']} {model} {s['attr'].get('Value2','')}")
        elif t == "voltage":
            body.append(f"V{nm} {nets['P']} {nets['N']} {s['attr'].get('Value','0')}")
        elif t == "bv":
            v = s["attr"].get("Value", "V=0")
            body.append(f"B{nm} {nets['P']} {nets['N']} {v}")
        elif t == "cap":
            body.append(f"C{nm} {nets['A']} {nets['B']} {s['attr'].get('Value','1p')}")
        elif t == "res":
            body.append(f"R{nm} {nets['A']} {nets['B']} {s['attr'].get('Value','1k')}")
        else:
            order = [q["name"] for q in asy_pins(t)]
            body.append(f"X{nm} " + " ".join(nets[n] for n in order) + f" {t}")

    if is_top:
        out.append(f"* top: {name}")
        out += body
        for d in directives:
            d = d.strip()
            if d.lower().startswith(".model"):
                continue
            out.append(d)
    else:
        ports = [q["name"] for q in asy_pins(name)]
        out.append(f".subckt {name} " + " ".join(ports))
        out += body
        out.append(f".ends {name}")


out = ["* generated by asc2spice.py from LTspice schematics",
       ".model NMOS nmos level=1",
       ".model PMOS pmos level=1",
       ".option defl=1u defw=1u"]
netlist(TOP[:-4] if TOP.endswith(".asc") else TOP, True, out, set())
out.append(".end")
print("\n".join(out))
