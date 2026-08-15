`timescale 1ns/1ps

module font5x7_rom_tb;
    reg clk = 1'b0;
    reg [5:0] glyph_slot = 6'd0;
    reg [2:0] row = 3'd0;
    wire [4:0] row_bits;

    font5x7_rom #(
        .INIT_FILE("fpga/src/assets/font5x7.mem")
    ) dut (
        .clk(clk),
        .glyph_slot(glyph_slot),
        .row(row),
        .row_bits(row_bits)
    );

    always #5 clk = ~clk;

    task expect_row;
        input [5:0] slot;
        input [2:0] row_index;
        input [4:0] expected;
        begin
            @(negedge clk);
            glyph_slot = slot;
            row = row_index;
            @(posedge clk);
            #1;
            if (row_bits !== expected) begin
                $display(
                    "FAIL: slot=%0d row=%0d got=%05b expected=%05b",
                    slot, row_index, row_bits, expected
                );
                $fatal(1);
            end
        end
    endtask

    initial begin
        expect_row(6'd0,  3'd0, 5'b00000); // space
        expect_row(6'd1,  3'd2, 5'b10011); // 0
        expect_row(6'd10, 3'd3, 5'b01111); // 9
        expect_row(6'd11, 3'd3, 5'b11111); // A
        expect_row(6'd36, 3'd6, 5'b11111); // Z
        expect_row(6'd37, 3'd3, 5'b11111); // +
        expect_row(6'd38, 3'd3, 5'b11111); // -
        expect_row(6'd39, 3'd0, 5'b00001); // /
        expect_row(6'd39, 3'd7, 5'b00000); // spacer row
        expect_row(6'd63, 3'd4, 5'b00000); // reserved slot
        $display("PASS: synchronous 5x7 font ROM rows");
        $finish;
    end
endmodule
