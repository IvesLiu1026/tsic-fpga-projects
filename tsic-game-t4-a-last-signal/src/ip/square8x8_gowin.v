`timescale 1ns/1ps

// Production implementation of the single shared depth-projector square.
// The same-named behavioral test implementation is excluded from the Gowin
// build, so production always infers exactly one MULT9X9 primitive.
module last_signal_square8x8 (
    input  wire [7:0] value,
    output wire [15:0] square
);
    wire [17:0] product;
    wire [8:0] cascade_a;
    wire [8:0] cascade_b;

    MULT9X9 u_mult (
        .DOUT(product),
        .SOA(cascade_a),
        .SOB(cascade_b),
        .A({1'b0, value}),
        .B({1'b0, value}),
        .SIA(9'd0),
        .SIB(9'd0),
        .ASEL(1'b0),
        .BSEL(1'b0),
        .ASIGN(1'b0),
        .BSIGN(1'b0),
        .CLK(1'b0),
        .CE(1'b1),
        .RESET(1'b0)
    );
    defparam u_mult.AREG = 1'b0;
    defparam u_mult.BREG = 1'b0;
    defparam u_mult.PIPE_REG = 1'b0;
    defparam u_mult.OUT_REG = 1'b0;

    assign square = product[15:0];
endmodule
