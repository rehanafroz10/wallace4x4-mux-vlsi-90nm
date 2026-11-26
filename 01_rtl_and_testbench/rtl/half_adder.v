// ============================================================================
// Module      : half_adder
// Project     : wallace4x4_mux (GPDK090)
// Description : Structural Half Adder (Sum = A ^ B, Cout = A & B)
// ============================================================================
`timescale 1ns/1ps

module half_adder (
    input  wire a,
    input  wire b,
    output wire sum,
    output wire cout
);
    xor u_xor (sum,  a, b);
    and u_and (cout, a, b);
endmodule
