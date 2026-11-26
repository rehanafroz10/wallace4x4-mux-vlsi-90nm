// ============================================================================
// Testbench   : tb_gls_single
// Project     : wallace4x4_mux (GPDK090)
// Description : Single-DUT Gate-Level + SDF verification (256 vectors).
//               Pass +define+DUT_CONV / +define+DUT_MUX / +define+DUT_DAD
//               and +define+SDF_PATH=\"...\"
// ============================================================================
`timescale 1ns/1ps

module tb_gls_single;
    reg  [3:0] A;
    reg  [3:0] B;
    wire [7:0] P;

    integer i, j;
    integer pass_cnt, fail_cnt;
    reg [7:0] expected;

`ifdef DUT_CONV
    wallace4x4_conv u_dut (.A(A), .B(B), .P(P));
`elsif DUT_MUX
    wallace4x4_mux u_dut (.A(A), .B(B), .P(P));
`elsif DUT_DAD
    wallace4x4_dadda u_dut (.A(A), .B(B), .P(P));
`endif

    initial begin
        `ifdef SDF_FILE
            $sdf_annotate(`SDF_FILE, u_dut, , , "MAXIMUM");
        `endif

        pass_cnt = 0;
        fail_cnt = 0;

        for (i = 0; i < 16; i = i + 1) begin
            for (j = 0; j < 16; j = j + 1) begin
                A = i[3:0];
                B = j[3:0];
                expected = i * j;
                #20;
                if (P === expected) begin
                    pass_cnt = pass_cnt + 1;
                end else begin
                    fail_cnt = fail_cnt + 1;
                    $display("GLS FAIL @ A=%0d B=%0d: exp=%0d got=%0d", A, B, expected, P);
                end
            end
        end

        $display("GLS RESULT: PASS=%0d FAIL=%0d", pass_cnt, fail_cnt);
        $finish;
    end
endmodule
