// ============================================================================
// Testbench   : tb_wallace4x4_gls
// Project     : wallace4x4_mux (GPDK090)
// Description : Gate-Level Simulation (GLS) with SDF back-annotation for
//               synthesized gsclib090 netlists (256 exhaustive vectors).
// ============================================================================
`timescale 1ns/1ps

module tb_wallace4x4_gls;
    reg  [3:0] A;
    reg  [3:0] B;
    wire [7:0] P_conv;
    wire [7:0] P_mux;
    wire [7:0] P_dadda;

    integer i, j;
    integer pass_conv, fail_conv;
    integer pass_mux,  fail_mux;
    integer pass_dad,  fail_dad;
    reg [7:0] expected;

    wallace4x4_conv  u_dut_conv  (.A(A), .B(B), .P(P_conv));
    wallace4x4_mux   u_dut_mux   (.A(A), .B(B), .P(P_mux));
    wallace4x4_dadda u_dut_dadda (.A(A), .B(B), .P(P_dadda));

    initial begin
        `ifdef USE_SDF
            $sdf_annotate("/home/vlsi20/wallace4x4_project/synthesis/out/wallace4x4_conv_preserved.sdf",  u_dut_conv,  , , "MAXIMUM");
            $sdf_annotate("/home/vlsi20/wallace4x4_project/synthesis/out/wallace4x4_mux_preserved.sdf",   u_dut_mux,   , , "MAXIMUM");
            $sdf_annotate("/home/vlsi20/wallace4x4_project/synthesis/out/wallace4x4_dadda_preserved.sdf", u_dut_dadda, , , "MAXIMUM");
        `endif

        pass_conv = 0; fail_conv = 0;
        pass_mux  = 0; fail_mux  = 0;
        pass_dad  = 0; fail_dad  = 0;

        for (i = 0; i < 16; i = i + 1) begin
            for (j = 0; j < 16; j = j + 1) begin
                A = i[3:0];
                B = j[3:0];
                expected = i * j;
                #20; // > worst-case path delay

                if (P_conv  === expected) pass_conv = pass_conv + 1; else fail_conv = fail_conv + 1;
                if (P_mux   === expected) pass_mux  = pass_mux  + 1; else fail_mux  = fail_mux  + 1;
                if (P_dadda === expected) pass_dad  = pass_dad  + 1; else fail_dad  = fail_dad  + 1;

                if (P_conv !== expected || P_mux !== expected || P_dadda !== expected) begin
                    $display("GLS FAIL @ A=%0d B=%0d: exp=%0d conv=%0d mux=%0d dadda=%0d",
                             A, B, expected, P_conv, P_mux, P_dadda);
                end
            end
        end

        $display("============================================================");
        $display("GATE-LEVEL + SDF SIMULATION SUMMARY (256 vectors)");
        $display("  wallace4x4_conv  : PASS=%0d, FAIL=%0d", pass_conv, fail_conv);
        $display("  wallace4x4_mux   : PASS=%0d, FAIL=%0d", pass_mux,  fail_mux);
        $display("  wallace4x4_dadda : PASS=%0d, FAIL=%0d", pass_dad,  fail_dad);
        $display("============================================================");
        if (fail_conv == 0 && fail_mux == 0 && fail_dad == 0)
            $display("GLS STATUS: ALL TESTS PASSED (100%%)");
        else
            $display("GLS STATUS: FAILURES DETECTED");
        $finish;
    end
endmodule
