`timescale 1ns/1ps

// Synchronous 5x7 font ROM.
//
// glyph_slot:
//    0       space / fallback
//    1..10   0..9
//   11..36   A..Z
//   37       +
//   38       -
//   39       /
//
// row_bits[4] is the left-most pixel. Rows 0..6 contain glyph data and
// row 7 is deliberately blank, so {glyph_slot, row} forms a compact 9-bit
// address that maps cleanly to one block RAM.
module font5x7_rom #(
    parameter INIT_FILE = "fpga/src/assets/font5x7.mem"
) (
    input  wire       clk,
    input  wire [5:0] glyph_slot,
    input  wire [2:0] row,
    output reg  [4:0] row_bits
);
    (* syn_ramstyle = "block_ram" *)
    reg [4:0] mem [0:511];

    initial begin
        $readmemh(INIT_FILE, mem);
    end

    always @(posedge clk)
        row_bits <= mem[{glyph_slot, row}];
endmodule
