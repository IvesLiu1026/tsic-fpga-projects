`timescale 1ns/1ps

// Single-port synchronous 4-bpp ROM.  Keeping the read registered is what lets
// Gowin infer BSRAM instead of turning the generated art into thousands of
// LUTs.  The renderer pipelines its scene color and hit metadata by the same
// one clock, so index zero can be composited as transparent without skew.
module bit_nut_index_rom #(
    parameter integer ADDR_WIDTH = 13,
    parameter integer DEPTH = 8192,
    parameter INIT_FILE =
        "fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem"
) (
    input  wire                  clk,
    input  wire [ADDR_WIDTH-1:0] address,
    output reg  [3:0]            data
);
    reg [3:0] memory [0:DEPTH-1];

    initial begin
        $readmemh(INIT_FILE, memory);
    end

    always @(posedge clk) begin
        data <= memory[address];
    end
endmodule
