`timescale 1ns/1ps

// Two independent synchronous indexed sprite ROMs. Keeping character and
// object atlases separate lets Gowin infer the natural 2-BSRAM + 1-BSRAM
// arrangement and lets the renderer request both pixels in the same cycle.
module spider_sprite_rom #(
    parameter CHARACTER_FILE = "src/assets/character_4bpp.mem",
    parameter OBJECT_FILE = "src/assets/object_4bpp.mem"
) (
    input  wire        clk,
    input  wire [12:0] character_addr,
    input  wire [12:0] object_addr,
    output reg  [3:0]  character_pixel,
    output reg  [3:0]  object_pixel
);
    // 8 frames x 24 x 32 = 6144 four-bit character pixels.
    (* syn_ramstyle = "block_ram" *)
    reg [3:0] character_mem [0:6143];

    // 8 frames x 24 x 24 = 4608 four-bit object pixels.
    (* syn_ramstyle = "block_ram" *)
    reg [3:0] object_mem [0:4607];

    initial begin
        $readmemh(CHARACTER_FILE, character_mem);
        $readmemh(OBJECT_FILE, object_mem);
    end

    always @(posedge clk) begin
        character_pixel <= character_mem[character_addr];
        object_pixel <= object_mem[object_addr];
    end
endmodule

