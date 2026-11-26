// ============================================================================
// Module      : wallace4x4_dadda
// Project     : wallace4x4_mux (GPDK090)
// Description : Dadda-style 4x4 Reduction Multiplier using MUX-based Full Adders
//               (Stage 1: 2 HA; Stage 2: 4 FA; Stage 3: 6-bit CPA = 2 HA + 4 FA)
// ============================================================================
`timescale 1ns/1ps

module wallace4x4_dadda (
    input  wire [3:0] A,
    input  wire [3:0] B,
    output wire [7:0] P
);
    wire [3:0] pp [3:0];

    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : gen_row
            for (j = 0; j < 4; j = j + 1) begin : gen_col
                and u_pp (pp[i][j], A[j], B[i]);
            end
        end
    endgenerate

    // Stage 1 (height <= 3): 2 HA
    wire s3_1, c3_1, s4_1, c4_1;
    half_adder u_ha_d1_3 (.a(pp[0][3]), .b(pp[1][2]), .sum(s3_1), .cout(c3_1));
    half_adder u_ha_d1_4 (.a(pp[1][3]), .b(pp[2][2]), .sum(s4_1), .cout(c4_1));

    // Stage 2 (height <= 2): 4 FA
    wire s2_2, c2_2, s3_2, c3_2, s4_2, c4_2, s5_2, c5_2;
    full_adder_mux u_fa_d2_2 (.a(pp[0][2]), .b(pp[1][1]), .cin(pp[2][0]), .sum(s2_2), .cout(c2_2));
    full_adder_mux u_fa_d2_3 (.a(s3_1),     .b(pp[2][1]), .cin(pp[3][0]), .sum(s3_2), .cout(c3_2));
    full_adder_mux u_fa_d2_4 (.a(s4_1),     .b(pp[3][1]), .cin(c3_1),     .sum(s4_2), .cout(c4_2));
    full_adder_mux u_fa_d2_5 (.a(pp[2][3]), .b(pp[3][2]), .cin(c4_1),     .sum(s5_2), .cout(c5_2));

    // Stage 3: 6-bit CPA (2 HA + 4 FA)
    wire c1, c2, c3, c4, c5;
    assign P[0] = pp[0][0];
    half_adder     u_ha_d3_1 (.a(pp[0][1]), .b(pp[1][0]),              .sum(P[1]), .cout(c1));
    half_adder     u_ha_d3_2 (.a(s2_2),     .b(c1),                    .sum(P[2]), .cout(c2));
    full_adder_mux u_fa_d3_3 (.a(s3_2),     .b(c2_2),     .cin(c2),    .sum(P[3]), .cout(c3));
    full_adder_mux u_fa_d3_4 (.a(s4_2),     .b(c3_2),     .cin(c3),    .sum(P[4]), .cout(c4));
    full_adder_mux u_fa_d3_5 (.a(s5_2),     .b(c4_2),     .cin(c4),    .sum(P[5]), .cout(c5));
    full_adder_mux u_fa_d3_6 (.a(pp[3][3]), .b(c5_2),     .cin(c5),    .sum(P[6]), .cout(P[7]));
endmodule
