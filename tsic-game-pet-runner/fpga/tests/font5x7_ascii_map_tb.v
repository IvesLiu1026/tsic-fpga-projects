`timescale 1ns/1ps

module font5x7_ascii_map_tb;
    reg [7:0] ascii;
    wire [5:0] glyph_slot;

    font5x7_ascii_map dut (
        .ascii(ascii),
        .glyph_slot(glyph_slot)
    );

    task expect_slot;
        input [7:0] char;
        input [5:0] expected;
        begin
            ascii = char;
            #1;
            if (glyph_slot !== expected) begin
                $display(
                    "FAIL: ascii=%02x got=%0d expected=%0d",
                    char, glyph_slot, expected
                );
                $fatal(1);
            end
        end
    endtask

    initial begin
        expect_slot(" ", 6'd0);
        expect_slot("0", 6'd1);
        expect_slot("9", 6'd10);
        expect_slot("A", 6'd11);
        expect_slot("Z", 6'd36);
        expect_slot("a", 6'd11);
        expect_slot("z", 6'd36);
        expect_slot("+", 6'd37);
        expect_slot("-", 6'd38);
        expect_slot("/", 6'd39);
        expect_slot("?", 6'd0);
        $display("PASS: ASCII-to-font-slot mapping");
        $finish;
    end
endmodule
