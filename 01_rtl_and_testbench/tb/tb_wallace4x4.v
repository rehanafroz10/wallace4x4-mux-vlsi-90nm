// ============================================================================
// Testbench   : tb_wallace4x4
// Project     : wallace4x4_mux (GPDK090)
// Description : Exhaustive 256-vector self-checking testbench for
//               wallace4x4_conv, wallace4x4_mux, and wallace4x4_dadda, plus
//               8-vector check for full_adder_conv and full_adder_mux.
// ============================================================================
`timescale 1ns/1ps

module tb_wallace4x4;
    reg  [3:0] A;
    reg  [3:0] B;
    wire [7:0] P_conv;
    wire [7:0] P_mux;
    wire [7:0] P_dadda;

    reg        fa_a, fa_b, fa_cin;
    wire       fa_c_sum, fa_c_cout;
    wire       fa_m_sum, fa_m_cout;

    integer i, j, k;
    integer pass_conv, fail_conv;
    integer pass_mux,  fail_mux;
    integer pass_dad,  fail_dad;
    integer pass_fa,   fail_fa;
    integer fd;
    reg [7:0] expected;

    // Instantiate Full Adders
    full_adder_conv u_fa_conv (.a(fa_a), .b(fa_b), .cin(fa_cin), .sum(fa_c_sum), .cout(fa_c_cout));
    full_adder_mux  u_fa_mux  (.a(fa_a), .b(fa_b), .cin(fa_cin), .sum(fa_m_sum), .cout(fa_m_cout));

    // Instantiate 4x4 Multipliers
    wallace4x4_conv  u_dut_conv  (.A(A), .B(B), .P(P_conv));
    wallace4x4_mux   u_dut_mux   (.A(A), .B(B), .P(P_mux));
    wallace4x4_dadda u_dut_dadda (.A(A), .B(B), .P(P_dadda));

    initial begin
        $dumpfile("/home/vlsi20/wallace4x4_project/sim/tb_wallace4x4.vcd");
        $dumpvars(0, tb_wallace4x4);

        fd = $fopen("/home/vlsi20/wallace4x4_project/results/rtl_vectors_256.csv", "w");
        $fwrite(fd, "idx,A,B,Expected,P_conv,P_mux,P_dadda,Status\n");

        pass_fa   = 0; fail_fa   = 0;
        pass_conv = 0; fail_conv = 0;
        pass_mux  = 0; fail_mux  = 0;
        pass_dad  = 0; fail_dad  = 0;

        // 1. Exhaustive 8-vector check on Full Adders
        for (k = 0; k < 8; k = k + 1) begin
            {fa_a, fa_b, fa_cin} = k[2:0];
            #5;
            if ({fa_c_cout, fa_c_sum} === (fa_a + fa_b + fa_cin) &&
                {fa_m_cout, fa_m_sum} === (fa_a + fa_b + fa_cin)) begin
                pass_fa = pass_fa + 1;
            end else begin
                fail_fa = fail_fa + 1;
                $display("FAIL FA @ %b%b%b: conv=%b%b mux=%b%b",
                         fa_a, fa_b, fa_cin, fa_c_cout, fa_c_sum, fa_m_cout, fa_m_sum);
            end
        end

        // 2. Exhaustive 256-vector check on all three 4x4 multipliers
        for (i = 0; i < 16; i = i + 1) begin
            for (j = 0; j < 16; j = j + 1) begin
                A = i[3:0];
                B = j[3:0];
                expected = i * j;
                #10;

                if (P_conv  === expected) pass_conv = pass_conv + 1; else fail_conv = fail_conv + 1;
                if (P_mux   === expected) pass_mux  = pass_mux  + 1; else fail_mux  = fail_mux  + 1;
                if (P_dadda === expected) pass_dad  = pass_dad  + 1; else fail_dad  = fail_dad  + 1;

                if (P_conv === expected && P_mux === expected && P_dadda === expected) begin
                    $fwrite(fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,PASS\n",
                            i*16+j, A, B, expected, P_conv, P_mux, P_dadda);
                end else begin
                    $fwrite(fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,FAIL\n",
                            i*16+j, A, B, expected, P_conv, P_mux, P_dadda);
                    $display("FAIL @ A=%0d B=%0d: exp=%0d conv=%0d mux=%0d dadda=%0d",
                             A, B, expected, P_conv, P_mux, P_dadda);
                end
            end
        end

        $fclose(fd);

        $display("============================================================");
        $display("RTL EXHAUSTIVE SIMULATION SUMMARY (256 vectors)");
        $display("  Full Adders (8 vectors) : PASS=%0d, FAIL=%0d", pass_fa, fail_fa);
        $display("  wallace4x4_conv         : PASS=%0d, FAIL=%0d", pass_conv, fail_conv);
        $display("  wallace4x4_mux          : PASS=%0d, FAIL=%0d", pass_mux,  fail_mux);
        $display("  wallace4x4_dadda        : PASS=%0d, FAIL=%0d", pass_dad,  fail_dad);
        $display("============================================================");

        if (fail_fa == 0 && fail_conv == 0 && fail_mux == 0 && fail_dad == 0)
            $display("OVERALL STATUS: ALL TESTS PASSED (100%%)");
        else
            $display("OVERALL STATUS: FAILURES DETECTED");

        $finish;
    end
endmodule
