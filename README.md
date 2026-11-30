# ECE322 — 5-Operation Signed ALU

Team project for **ECE322 Electronic Circuits**. A 4-bit signed (two's complement) ALU with an
8-bit sign-extended result and three flags, built two ways:

- **Part A:** transistor-level CMOS in **LTspice**
- **Part B:** structural (gates-only) **Verilog** simulated in **ModelSim**

| Mode `M[2:0]` | Operation | Result range |
|---|---|---|
| `000` | A + B | −16 … +14 |
| `001` | A − B | −15 … +15 |
| `010` | A × B | −56 … +64 |
| `011` | A % B (sign follows A, B=0 → 0 and DZF=1) | −7 … +7 |
| `100` | A >>> B (B unsigned shift amount) | −8 … +7 |

Flags: **SF** = C[7], **ZF** = all result bits zero, **DZF** = B = 0 during MOD.

## Repository layout

```
PartA_LTspice/   CMOS cells (.asc schematics + .asy symbols) and testbenches (tb_*.asc)
PartB_Verilog/   cells.v, ops.v (gate-level ALU), tb_alu.v (self-checking testbench), run.do
Docs/            Design explanations for Part A and Part B (PDF)
```

## Part A — how to open

1. Keep every file of `PartA_LTspice/` in **one folder** (LTspice finds the symbols next to the schematic).
2. Open any `tb_*.asc`, press **Run**, then click the nets listed in the `Plot:` comment.
   The expected result is written in the `Expected:` comment.

### Build status

| Phase | Block | Status |
|---|---|---|
| 1 — cells | my_inv, my_buffer, my_nand2, my_Nor, my_Nor_4_Input, my_and, my_and_3_Input, my_or, my_xor, MUX_2x1, half_adder, Full_adder (28T mirror) | ✅ verified (truth tables, bulk connections) |
| 2 — helpers | my_rca4 | ✅ verified (all 512 cases) |
| 2 — helpers | my_MUX2x4 | ✅ verified |
| 2 — helpers | my_mux2_8, my_sext4_8, my_cneg4, my_div_step | ⏳ in progress |
| 3 — operations | blk_add, blk_sub, blk_mul, blk_mod, blk_asr | ⏳ |
| 4 — integration | output mux, flags, alu_top | ⏳ |
| 5 — measurements | worst/best-case delay and power | ⏳ |

### Conventions

- Cell prefix `my_`, operation blocks `blk_`, testbenches `tb_` (testbenches have no symbol).
- Every cell has `Vdd` and `GND` pins; in testbenches tie `GND` straight to the ground symbol.
- PMOS bulk → `Vdd`, NMOS bulk → `GND`, connected **at the pin** (not the end of the lead line).
- Never rename a cell or move its symbol pins once other schematics use it.

## Part B — how to run

```
cd PartB_Verilog
vsim -do run.do
```

`tb_alu.v` checks all 1,280 combinations (5 modes × 16 × 16) and prints `DONE: 1280 vectors, 0 errors`.
The design files use gate primitives only — no `+ - * % >> >>> {}`.
