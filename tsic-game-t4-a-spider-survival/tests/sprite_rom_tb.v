`timescale 1ns/1ps

module sprite_rom_tb;
    reg clk = 1'b0;
    reg [12:0] character_addr = 13'd0;
    reg [12:0] object_addr = 13'd0;
    wire [3:0] character_pixel;
    wire [3:0] object_pixel;

    integer index;
    integer character_nonzero = 0;
    integer object_nonzero = 0;

    always #1 clk = ~clk;

    spider_sprite_rom #(
        .CHARACTER_FILE("src/assets/character_4bpp.mem"),
        .OBJECT_FILE("src/assets/object_4bpp.mem")
    ) dut (
        .clk(clk),
        .character_addr(character_addr),
        .object_addr(object_addr),
        .character_pixel(character_pixel),
        .object_pixel(object_pixel)
    );

    initial begin
        // Prime the synchronous outputs, then scan every character word and
        // every object word at least once. Counts catch an empty or failed ROM
        // initialization without tying the test to one artistic pixel.
        @(posedge clk);
        #1;
        for (index = 0; index < 6144; index = index + 1) begin
            character_addr = index[12:0];
            object_addr = (index % 4608);
            @(posedge clk);
            #1;
            if (character_pixel != 4'd0)
                character_nonzero = character_nonzero + 1;
            if ((index < 4608) && (object_pixel != 4'd0))
                object_nonzero = object_nonzero + 1;
        end

        if (character_nonzero < 800) begin
            $display("FAIL: character ROM contains only %0d foreground words",
                     character_nonzero);
            $finish(1);
        end
        if (object_nonzero < 500) begin
            $display("FAIL: object ROM contains only %0d foreground words",
                     object_nonzero);
            $finish(1);
        end
        $display("PASS: sprite ROM character=%0d object=%0d foreground words",
                 character_nonzero, object_nonzero);
        $finish;
    end
endmodule

