`timescale 1ns/1ps

// Simulation/inference implementation.  FPGA source lists may replace this
// file with a device-specific module of the same interface.
module last_signal_square8x8 (
    input  wire [7:0]  value,
    output wire [15:0] square
);
    assign square = value * value;
endmodule
