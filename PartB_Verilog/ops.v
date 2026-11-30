// ========== Addition ==========
module alu_add (input [3:0] A, B, output [7:0] C);
  supply0 gnd;
  add5_sext8 u (A, B, gnd, C);
endmodule

// ========== Subtraction: A plus (not B) plus carry-in 1 ==========
module alu_sub (input [3:0] A, B, output [7:0] C);
  supply1 vdd;
  wire [3:0] nb;
  not n0 (nb[0], B[0]);
  not n1 (nb[1], B[1]);
  not n2 (nb[2], B[2]);
  not n3 (nb[3], B[3]);
  add5_sext8 u (A, nb, vdd, C);
endmodule

// ========== Multiplication: modified Baugh-Wooley 4x4 signed ==========
module alu_mul (input [3:0] A, B, output [7:0] C);
  supply0 gnd; supply1 vdd;
  wire [3:0] r0, r1, r2, r3;          // partial-product rows
  and  p00 (C[0],  A[0], B[0]);
  and  p10 (r0[0], A[1], B[0]);
  and  p20 (r0[1], A[2], B[0]);
  nand n30 (r0[2], A[3], B[0]);
  buf  k4  (r0[3], vdd);              // constant 1 at bit 4
  and  p01 (r1[0], A[0], B[1]);
  and  p11 (r1[1], A[1], B[1]);
  and  p21 (r1[2], A[2], B[1]);
  nand n31 (r1[3], A[3], B[1]);
  and  p02 (r2[0], A[0], B[2]);
  and  p12 (r2[1], A[1], B[2]);
  and  p22 (r2[2], A[2], B[2]);
  nand n32 (r2[3], A[3], B[2]);
  nand n03 (r3[0], A[0], B[3]);
  nand n13 (r3[1], A[1], B[3]);
  nand n23 (r3[2], A[2], B[3]);
  and  p33 (r3[3], A[3], B[3]);
  // row 1: bits 1..4
  wire [3:0] s1, t2, s2, t3, s3;
  wire c1, c2, c3;
  rca4 add1 (r0, r1, gnd, s1, c1);
  buf  o1 (C[1], s1[0]);
  buf  q20 (t2[0], s1[1]);  buf q21 (t2[1], s1[2]);
  buf  q22 (t2[2], s1[3]);  buf q23 (t2[3], c1);
  // row 2: bits 2..5
  rca4 add2 (t2, r2, gnd, s2, c2);
  buf  o2 (C[2], s2[0]);
  buf  q30 (t3[0], s2[1]);  buf q31 (t3[1], s2[2]);
  buf  q32 (t3[2], s2[3]);  buf q33 (t3[3], c2);
  // row 3: bits 3..7
  rca4 add3 (t3, r3, gnd, s3, c3);
  buf  o3 (C[3], s3[0]);
  buf  o4 (C[4], s3[1]);
  buf  o5 (C[5], s3[2]);
  buf  o6 (C[6], s3[3]);
  not  o7 (C[7], c3);                 // adding constant 1 at bit 7 = inverting the carry
endmodule

// ========== helpers for modulus ==========
// y = a when s=0, two's-complement negation of a when s=1
module cneg4 (input [3:0] a, input s, output [3:0] y);
  wire [3:0] x; wire c1, c2, c3, c4;
  xor x0 (x[0], a[0], s);
  xor x1 (x[1], a[1], s);
  xor x2 (x[2], a[2], s);
  xor x3 (x[3], a[3], s);
  ha h0 (x[0], s,  y[0], c1);
  ha h1 (x[1], c1, y[1], c2);
  ha h2 (x[2], c2, y[2], c3);
  ha h3 (x[3], c3, y[3], c4);
endmodule

// one restoring-division step: t = r shifted left with abit in;
// output = (t minus d) if t >= d, otherwise t (restore)
module div_step (input [3:0] r, input abit, input [3:0] d, output [3:0] rn);
  supply1 vdd;
  wire [3:0] t, nd, diff; wire nob;      // nob = 1 means no borrow (t >= d)
  buf b0 (t[0], abit);
  buf b1 (t[1], r[0]);
  buf b2 (t[2], r[1]);
  buf b3 (t[3], r[2]);                   // r[3] is always 0 since r < d <= 8
  not i0 (nd[0], d[0]);
  not i1 (nd[1], d[1]);
  not i2 (nd[2], d[2]);
  not i3 (nd[3], d[3]);
  rca4  sub (t, nd, vdd, diff, nob);
  mux2_4 sel (t, diff, nob, rn);
endmodule

// ========== Modulus: sign of result follows A; B = 0 gives 0 ==========
module alu_mod (input [3:0] A, B, output [7:0] C, output dz);
  supply0 gnd;
  wire [3:0] ua, ub, r1, r2, r3, r4, rs, zero4;
  wire [7:0] cx; wire ndz;
  nor  z (dz, B[0], B[1], B[2], B[3]);   // divisor is zero
  not  nz (ndz, dz);
  cneg4 abs_a (A, A[3], ua);             // |A|  (A = 1000 gives 1000, read as unsigned 8: OK)
  cneg4 abs_b (B, B[3], ub);             // |B|
  buf  zr0 (zero4[0], gnd); buf zr1 (zero4[1], gnd);
  buf  zr2 (zero4[2], gnd); buf zr3 (zero4[3], gnd);
  div_step s3 (zero4, ua[3], ub, r1);
  div_step s2 (r1,    ua[2], ub, r2);
  div_step s1 (r2,    ua[1], ub, r3);
  div_step s0 (r3,    ua[0], ub, r4);    // r4 = |A| mod |B|
  cneg4 fix (r4, A[3], rs);              // remainder takes sign of A
  sext4_8 ext (rs, cx);
  and m0 (C[0], cx[0], ndz);  and m1 (C[1], cx[1], ndz);
  and m2 (C[2], cx[2], ndz);  and m3 (C[3], cx[3], ndz);
  and m4 (C[4], cx[4], ndz);  and m5 (C[5], cx[5], ndz);
  and m6 (C[6], cx[6], ndz);  and m7 (C[7], cx[7], ndz);
endmodule

// ========== Arithmetic shift right (B unsigned, 0..15) ==========
module alu_asr (input [3:0] A, B, output [7:0] C);
  wire [3:0] y1, y2, y3, sgn; wire sat;
  // stage 1: shift by 1 if B[0]
  mux2 a0 (A[0], A[1], B[0], y1[0]);
  mux2 a1 (A[1], A[2], B[0], y1[1]);
  mux2 a2 (A[2], A[3], B[0], y1[2]);
  mux2 a3 (A[3], A[3], B[0], y1[3]);
  // stage 2: shift by 2 if B[1]
  mux2 b0 (y1[0], y1[2], B[1], y2[0]);
  mux2 b1 (y1[1], y1[3], B[1], y2[1]);
  mux2 b2 (y1[2], y1[3], B[1], y2[2]);
  mux2 b3 (y1[3], y1[3], B[1], y2[3]);
  // stage 3: any shift >= 4 leaves only sign bits
  or   o (sat, B[2], B[3]);
  buf  s0 (sgn[0], A[3]); buf s1 (sgn[1], A[3]);
  buf  s2 (sgn[2], A[3]); buf s3 (sgn[3], A[3]);
  mux2_4 st (y2, sgn, sat, y3);
  sext4_8 ext (y3, C);
endmodule

// ========== Flags ==========
module alu_flags (input [7:0] R, input dz_raw, input is_mod,
                  output SF, output ZF, output DZF);
  buf  s (SF, R[7]);
  nor  z (ZF, R[0], R[1], R[2], R[3], R[4], R[5], R[6], R[7]);
  and  d (DZF, dz_raw, is_mod);
endmodule

// ========== Top level ==========
// M: 000 ADD, 001 SUB, 010 MUL, 011 MOD, 100 ASR  (101 to 111 alias ASR)
module alu (input [3:0] A, B, input [2:0] M,
            output [7:0] C, output SF, ZF, DZF);
  wire [7:0] c_add, c_sub, c_mul, c_mod, c_asr, x0, x1, y;
  wire dz, nm2, is_mod;
  alu_add u_add (A, B, c_add);
  alu_sub u_sub (A, B, c_sub);
  alu_mul u_mul (A, B, c_mul);
  alu_mod u_mod (A, B, c_mod, dz);
  alu_asr u_asr (A, B, c_asr);
  mux2_8 l0 (c_add, c_sub, M[0], x0);
  mux2_8 l1 (c_mul, c_mod, M[0], x1);
  mux2_8 l2 (x0,    x1,    M[1], y);
  mux2_8 l3 (y,     c_asr, M[2], C);
  not  i (nm2, M[2]);
  and  g (is_mod, nm2, M[1], M[0]);
  alu_flags u_f (C, dz, is_mod, SF, ZF, DZF);
endmodule
