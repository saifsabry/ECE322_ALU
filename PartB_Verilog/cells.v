// ========== basic cells (gate primitives only) ==========
module ha (input a, b, output s, c);
  xor g1 (s, a, b);
  and g2 (c, a, b);
endmodule

module fa (input a, b, cin, output s, cout);
  wire x, c1, c2;
  xor g1 (x, a, b);
  xor g2 (s, x, cin);
  and g3 (c1, a, b);
  and g4 (c2, x, cin);
  or  g5 (cout, c1, c2);
endmodule

// y = sel ? b : a
module mux2 (input a, b, sel, output y);
  wire ns, t0, t1;
  not g1 (ns, sel);
  and g2 (t0, a, ns);
  and g3 (t1, b, sel);
  or  g4 (y, t0, t1);
endmodule

module mux2_4 (input [3:0] a, b, input sel, output [3:0] y);
  mux2 m0 (a[0], b[0], sel, y[0]);
  mux2 m1 (a[1], b[1], sel, y[1]);
  mux2 m2 (a[2], b[2], sel, y[2]);
  mux2 m3 (a[3], b[3], sel, y[3]);
endmodule

module mux2_8 (input [7:0] a, b, input sel, output [7:0] y);
  mux2_4 lo (a[3:0], b[3:0], sel, y[3:0]);
  mux2_4 hi (a[7:4], b[7:4], sel, y[7:4]);
endmodule

// 4-bit ripple-carry adder
module rca4 (input [3:0] a, b, input cin, output [3:0] s, output cout);
  wire c1, c2, c3;
  fa f0 (a[0], b[0], cin, s[0], c1);
  fa f1 (a[1], b[1], c1,  s[1], c2);
  fa f2 (a[2], b[2], c2,  s[2], c3);
  fa f3 (a[3], b[3], c3,  s[3], cout);
endmodule

// 5-bit signed add of two 4-bit signed numbers, result sign-extended to 8 bits
module add5_sext8 (input [3:0] a, bx, input cin, output [7:0] y);
  wire c4, c5unused, s4;
  rca4 r (a, bx, cin, y[3:0], c4);
  fa   f4 (a[3], bx[3], c4, s4, c5unused);   // bit 4 = sign-extended column
  buf  b4 (y[4], s4);
  buf  b5 (y[5], s4);
  buf  b6 (y[6], s4);
  buf  b7 (y[7], s4);
endmodule

// sign-extend a 4-bit signed value to 8 bits
module sext4_8 (input [3:0] a, output [7:0] y);
  buf b0 (y[0], a[0]);
  buf b1 (y[1], a[1]);
  buf b2 (y[2], a[2]);
  buf b3 (y[3], a[3]);
  buf b4 (y[4], a[3]);
  buf b5 (y[5], a[3]);
  buf b6 (y[6], a[3]);
  buf b7 (y[7], a[3]);
endmodule
