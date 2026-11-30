`timescale 1ns/1ps
module tb_alu;
  reg  [3:0] A, B; reg [2:0] M;
  wire [7:0] C; wire SF, ZF, DZF;
  integer a, b, m, errors;
  reg signed [7:0] exp; reg signed [3:0] sa, sb; reg exp_dz;

  alu dut (.A(A), .B(B), .M(M), .C(C), .SF(SF), .ZF(ZF), .DZF(DZF));

  // golden model (behavioral, testbench only)
  task golden;
    begin
      sa = A; sb = B; exp_dz = 0;
      case (M)
        3'd0: exp = sa + sb;
        3'd1: exp = sa - sb;
        3'd2: exp = sa * sb;
        3'd3: if (B == 0) begin exp = 0; exp_dz = 1; end
              else exp = sa % sb;          // Verilog % : sign follows dividend
        default: exp = sa >>> B;
      endcase
    end
  endtask

  initial begin
    errors = 0;
    for (m = 0; m < 5; m = m + 1)
      for (a = 0; a < 16; a = a + 1)
        for (b = 0; b < 16; b = b + 1) begin
          M = m; A = a; B = b;
          golden; #10;
          if (C !== exp || SF !== exp[7] || ZF !== (exp == 0) || DZF !== exp_dz) begin
            errors = errors + 1;
            $display("FAIL M=%0d A=%0d B=%0d -> C=%0d exp=%0d SF%b ZF%b DZ%b",
                     M, sa, sb, $signed(C), exp, SF, ZF, DZF);
          end
        end
    $display("DONE: %0d vectors, %0d errors", 5*256, errors);
    $finish;
  end
endmodule
