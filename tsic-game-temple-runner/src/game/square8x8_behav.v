`timescale 1ns/1ps

// Simulation implementation. Official builds replace this module with the
// device-specific MULT9X9 wrapper in src/ip.
module square8x8 (
    input  wire [7:0] value,
    output wire [15:0] square
);
    assign square = value * value;
endmodule
