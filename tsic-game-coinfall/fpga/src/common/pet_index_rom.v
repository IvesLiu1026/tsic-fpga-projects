`timescale 1ns/1ps

module pet_index_rom #(
    parameter INIT_FILE = "fpga/src/assets/player_pet_4bpp.mem"
) (
    input  wire        clk,
    input  wire [11:0] addr,
    output reg  [3:0]  data
);
    reg [3:0] mem [0:4095];

    initial begin
        $readmemh(INIT_FILE, mem);
    end

    always @(posedge clk)
        data <= mem[addr];
endmodule
