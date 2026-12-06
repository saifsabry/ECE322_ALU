# ngspice check flow

Runs the LTspice testbenches in ngspice, without opening LTspice.

    python3 run_tb.py ../PartA_LTspice tb_my_cneg4.asc

- `asc2spice.py` converts a `.asc` schematic and every `.asc`/`.asy` block under it into one SPICE netlist with `.subckt`s.
- `run_tb.py` runs that netlist in ngspice and checks `V(Yval) - V(Exp)` 15 ns into every 20 ns slot, the same way the `.meas` lines do in LTspice. Prints PASS when `toterr = 0`.

Notes:
- MOSFETs use ngspice's default level-1 `NMOS`/`PMOS` (defl = defw = 1u), close to LTspice's defaults but not identical. Use it for logic checks. Measure delay and power in LTspice with the official model.
- Checked against LTspice: `tb_my_MUX2x8` and `tb_my_sign_extent4_8` give `toterr = 0` in both. A planted bug (Y7 wired to A0) is caught.
