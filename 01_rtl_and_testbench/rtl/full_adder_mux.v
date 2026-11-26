// ============================================================================
// Module      : mux2_1 & full_adder_mux
// Project     : wallace4x4_mux (GPDK090)
// Description : Design 2 (Proposed, IEEE BITCON-24 Fig. 2)
//               x    = B ^ Cin
//               Sum  = x ? ~A : A
//               Cout = x ?  A : B
// ============================================================================
`timescale 1ns/1ps

module mux2_1 (
    input  wire d0,
    input  wire d1,
    input  wire sel,
    output wire y
);
    assign y = sel ? d1 : d0;
endmodule

module full_adder_mux (
    input  wire a,
    input  wire b,
    input  wire cin,
    output wire sum,
    output wire cout
);
    wire x;
    wire a_bar;

    xor    u_xor_bc  (x, b, cin);
    not    u_inv_a   (a_bar, a);

    mux2_1 u_mux_sum (
        .d0  (a),
        .d1  (a_bar),
        .sel (x),
        .y   (sum)
    );

    mux2_1 u_mux_cout (
        .d0  (b),
        .d1  (a),
        .sel (x),
        .y   (cout)
    );
endmodule
