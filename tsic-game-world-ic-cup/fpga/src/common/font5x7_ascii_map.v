`timescale 1ns/1ps

// Small ASCII-to-slot mapper for font5x7_rom. Lower-case input is folded
// onto the corresponding upper-case glyph; unsupported characters become
// a blank.
module font5x7_ascii_map (
    input  wire [7:0] ascii,
    output reg  [5:0] glyph_slot
);
    always @* begin
        if (ascii >= "0" && ascii <= "9")
            glyph_slot = 6'd1 + (ascii - "0");
        else if (ascii >= "A" && ascii <= "Z")
            glyph_slot = 6'd11 + (ascii - "A");
        else if (ascii >= "a" && ascii <= "z")
            glyph_slot = 6'd11 + (ascii - "a");
        else begin
            case (ascii)
                "+": glyph_slot = 6'd37;
                "-": glyph_slot = 6'd38;
                "/": glyph_slot = 6'd39;
                default: glyph_slot = 6'd0;
            endcase
        end
    end
endmodule
