`timescale 1ns/1ps

module bcd_display_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg [19:0] score = 20'd123456;
    reg [19:0] high_score = 20'd654321;
    reg [19:0] rank2_score = 20'd222222;
    reg [19:0] rank3_score = 20'd111111;
    reg [11:0] coins = 12'd987;
    wire [23:0] score_bcd;
    wire [23:0] high_score_bcd;
    wire [23:0] rank2_score_bcd;
    wire [23:0] rank3_score_bcd;
    wire [11:0] coin_bcd;

    always #5 clk = ~clk;

    coinfall_bcd_display dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .score(score),
        .high_score(high_score),
        .rank2_score(rank2_score),
        .rank3_score(rank3_score),
        .coins(coins),
        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd),
        .coin_bcd(coin_bcd)
    );

    initial begin
        repeat (3) @(posedge clk);
        resetn = 1;
        @(negedge clk);
        frame_tick = 1;
        @(negedge clk);
        frame_tick = 0;
        repeat (150) @(posedge clk);

        if (score_bcd !== 24'h123456)
            $fatal(1, "score BCD=%h", score_bcd);
        if (high_score_bcd !== 24'h654321)
            $fatal(1, "high score BCD=%h", high_score_bcd);
        if (rank2_score_bcd !== 24'h222222)
            $fatal(1, "rank 2 BCD=%h", rank2_score_bcd);
        if (rank3_score_bcd !== 24'h111111)
            $fatal(1, "rank 3 BCD=%h", rank3_score_bcd);
        if (coin_bcd !== 12'h987)
            $fatal(1, "coin BCD=%h", coin_bcd);
        $display("PASS: score, best, and coins share one BCD engine");
        $finish;
    end
endmodule
