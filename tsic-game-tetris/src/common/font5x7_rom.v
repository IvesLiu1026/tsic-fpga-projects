`timescale 1ns / 1ps

// One synchronous BSRAM-backed row lookup. The renderer supplies the compact
// 5-bit glyph slot directly, avoiding an ASCII-to-slot decoder in the pixel
// path. Slots are 0-9, A/B/C/D/E/G/H/I/L/M/N/O/P/R/S/T/U/V/F/X/Z, then blank.
module font5x7_rom (
    input  wire       clk,
    input  wire       ce,
    input  wire [4:0] glyph,
    input  wire [2:0] row,
    output reg  [4:0] bits
);
    reg [4:0] mem [0:255];

    initial begin
        $readmemb("src/assets/font5x7.mem", mem);
    end

    always @(posedge clk)
        if (ce)
            bits <= mem[{glyph, row}];
endmodule
