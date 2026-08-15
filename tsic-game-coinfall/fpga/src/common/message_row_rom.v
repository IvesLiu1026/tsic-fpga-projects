`timescale 1ns/1ps

// Sixteen fixed arcade labels, each up to 16 characters and eight font rows.
// Pre-rendering static text moves the large message decoder out of LUT fabric.
module message_row_rom #(
    parameter INIT_FILE = "fpga/src/assets/message5x7.mem"
) (
    input  wire       clk,
    input  wire [3:0] message,
    input  wire [3:0] index,
    input  wire [2:0] row,
    output reg  [4:0] row_bits
);
    (* syn_ramstyle = "block_ram" *)
    reg [4:0] mem [0:2047];

    initial begin
        $readmemb(INIT_FILE, mem);
    end

    always @(posedge clk)
        row_bits <= mem[{message, index, row}];
endmodule
