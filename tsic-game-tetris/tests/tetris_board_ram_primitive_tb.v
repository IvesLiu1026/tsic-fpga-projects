`timescale 1ns / 1ps

module tetris_board_ram_primitive_tb;
    reg clk = 1'b0;
    reg [4:0] video_addr = 5'd0;
    wire [9:0] video_row;
    reg [4:0] game_addr = 5'd0;
    reg [9:0] game_wdata = 10'd0;
    reg game_we = 1'b0;
    wire [9:0] game_row;

    always #5 clk = ~clk;

    tetris_board_ram dut (
        .clk(clk),
        .video_addr(video_addr),
        .video_row(video_row),
        .game_addr(game_addr),
        .game_wdata(game_wdata),
        .game_we(game_we),
        .game_row(game_row)
    );

    task expect_rows;
        input [9:0] expected;
        begin
            if (video_row !== expected || game_row !== expected) begin
                $display("FAIL: mirrored SDP rows video=%03x game=%03x expected=%03x",
                         video_row, game_row, expected);
                $fatal(1);
            end
        end
    endtask

    initial begin
        repeat (2) @(posedge clk);
        #1 expect_rows(10'd0);

        video_addr = 5'd5;
        game_addr = 5'd5;
        game_wdata = 10'h155;
        game_we = 1'b1;
        @(posedge clk);
        #1 game_we = 1'b0;
        @(posedge clk);
        #1 expect_rows(10'h155);

        video_addr = 5'd19;
        game_addr = 5'd19;
        game_wdata = 10'h2aa;
        game_we = 1'b1;
        @(posedge clk);
        #1 game_we = 1'b0;
        @(posedge clk);
        #1 expect_rows(10'h2aa);

        video_addr = 5'd5;
        game_addr = 5'd5;
        @(posedge clk);
        #1 expect_rows(10'h155);

        $display("PASS: Gowin SDP board mirrors game and video ports");
        $finish;
    end
endmodule
