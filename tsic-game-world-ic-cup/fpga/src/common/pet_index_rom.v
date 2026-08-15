`timescale 1ns/1ps

module pet_index_rom #(
    parameter INIT_FILE = "fpga/src/assets/player_pet_4bpp.mem"
) (
    input  wire        clk,
    input  wire [13:0] addr,
    output reg  [3:0]  data
);
    // 5 players x 2 poses x 32 x 32 = 10240 four-bit pixels.
    (* syn_ramstyle = "block_ram" *)
    reg [3:0] mem [0:10239];

    initial begin
        $readmemh(INIT_FILE, mem);
    end

    always @(posedge clk)
        data <= mem[addr];
endmodule
