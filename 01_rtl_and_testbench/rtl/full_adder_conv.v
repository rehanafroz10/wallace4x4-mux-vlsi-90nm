// ============================================================================
// Module      : full_adder_conv
// Project     : wallace4x4_mux (GPDK090)
// Description : Design 1 (Baseline) - Conventional Static Full Adder
//               Sum  = A ^ B ^ Cin
//               Cout = (A & B) | (Cin & (A ^ B))
// ============================================================================
`timescale 1ns/1ps

module full_adder_conv (
    input  wire a,
    input  wire b,
    input  wire cin,
    output wire sum,
    output wire cout
);
    wire axb;
    wire ab;
    wire c_axb;

    xor u_xor1 (axb,   a, b);
    xor u_xor2 (sum,   axb, cin);
    and u_and1 (ab,    a, b);
    and u_and2 (c_axb, cin, axb);
    or  u_or1  (cout,  ab, c_axb);
endmodule
