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
    reg [7:0] combo_count = 8'd123;
    reg [7:0] roulette_timer = 8'd45;
    wire [23:0] score_bcd;
    wire [23:0] high_score_bcd;
    wire [23:0] rank2_score_bcd;
    wire [23:0] rank3_score_bcd;
    wire [11:0] coin_bcd;
    wire [11:0] combo_bcd;
    wire [11:0] roulette_bcd;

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
        .combo_count(combo_count),
        .roulette_timer(roulette_timer),
        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd),
        .coin_bcd(coin_bcd),
        .combo_bcd(combo_bcd),
        .roulette_bcd(roulette_bcd)
    );

    initial begin
        repeat (3) @(posedge clk);
        resetn = 1;
        @(negedge clk);
        frame_tick = 1;
        @(negedge clk);
        frame_tick = 0;
        repeat (210) @(posedge clk);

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
        if (combo_bcd !== 12'h123)
            $fatal(1, "combo BCD=%h", combo_bcd);
        if (roulette_bcd !== 12'h045)
            $fatal(1, "roulette timer BCD=%h", roulette_bcd);
        $display("PASS: scores, counters, and timers share one BCD engine");
        $finish;
    end
endmodule
