// ============================================================================
// Module      : wallace4x4_conv
// Project     : wallace4x4_mux (GPDK090)
// Description : Design 1 (Baseline) 4x4 Wallace Tree Multiplier using
//               conventional Full Adders (4 HA + 8 FA + 16 AND2)
// ============================================================================
`timescale 1ns/1ps

module wallace4x4_conv (
    input  wire [3:0] A,
    input  wire [3:0] B,
    output wire [7:0] P
);
    // Partial products pp[row=B_idx][col=A_idx]
    wire [3:0] pp [3:0];

    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : gen_row
            for (j = 0; j < 4; j = j + 1) begin : gen_col
                and u_pp (pp[i][j], A[j], B[i]);
            end
        end
    endgenerate

    // Stage 1 intermediate wires
    wire s_1_1, c_1_1;
    wire s_1_2, c_1_2;
    wire s_1_3, c_1_3;
    wire s_1_4, c_1_4;

    // Stage 2 intermediate wires
    wire s_2_2, c_2_2;
    wire s_2_3, c_2_3;
    wire s_2_4, c_2_4;
    wire s_2_5, c_2_5;

    // Stage 3 final CPA carries
    wire c3, c4, c5;

    // Bit 0 direct
    assign P[0] = pp[0][0];

    // Stage 1: 1 HA + 3 FA
    half_adder      u_ha_1_1 (.a(pp[0][1]), .b(pp[1][0]),                .sum(s_1_1), .cout(c_1_1));
    full_adder_conv u_fa_1_2 (.a(pp[0][2]), .b(pp[1][1]), .cin(pp[2][0]), .sum(s_1_2), .cout(c_1_2));
    full_adder_conv u_fa_1_3 (.a(pp[0][3]), .b(pp[1][2]), .cin(pp[2][1]), .sum(s_1_3), .cout(c_1_3));
    full_adder_conv u_fa_1_4 (.a(pp[1][3]), .b(pp[2][2]), .cin(pp[3][1]), .sum(s_1_4), .cout(c_1_4));

    // Bit 1 direct from Stage 1 HA1
    assign P[1] = s_1_1;

    // Stage 2: 2 HA + 2 FA
    half_adder      u_ha_2_2 (.a(s_1_2),    .b(c_1_1),                    .sum(s_2_2), .cout(c_2_2));
    full_adder_conv u_fa_2_3 (.a(s_1_3),    .b(pp[3][0]), .cin(c_1_2),    .sum(s_2_3), .cout(c_2_3));
    half_adder      u_ha_2_4 (.a(s_1_4),    .b(c_1_3),                    .sum(s_2_4), .cout(c_2_4));
    full_adder_conv u_fa_2_5 (.a(pp[2][3]), .b(pp[3][2]), .cin(c_1_4),    .sum(s_2_5), .cout(c_2_5));

    // Bit 2 direct from Stage 2 HA2
    assign P[2] = s_2_2;

    // Stage 3: Final 4-bit CPA (1 HA + 3 FA)
    half_adder      u_ha_3_3 (.a(s_2_3),    .b(c_2_2),                    .sum(P[3]),  .cout(c3));
    full_adder_conv u_fa_3_4 (.a(s_2_4),    .b(c_2_3),    .cin(c3),       .sum(P[4]),  .cout(c4));
    full_adder_conv u_fa_3_5 (.a(s_2_5),    .b(c_2_4),    .cin(c4),       .sum(P[5]),  .cout(c5));
    full_adder_conv u_fa_3_6 (.a(pp[3][3]), .b(c_2_5),    .cin(c5),       .sum(P[6]),  .cout(P[7]));
endmodule
