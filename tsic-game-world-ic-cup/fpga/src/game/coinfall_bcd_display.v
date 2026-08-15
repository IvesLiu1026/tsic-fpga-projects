`timescale 1ns/1ps

// Score and coin count share one sequential double-dabble converter.
module coinfall_bcd_display (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire [19:0] score,
    input  wire [19:0] high_score,
    input  wire [19:0] rank2_score,
    input  wire [19:0] rank3_score,
    input  wire [11:0] coins,
    input  wire [7:0]  combo_count,
    input  wire [7:0]  roulette_timer,
    output reg  [23:0] score_bcd,
    output reg  [23:0] high_score_bcd,
    output reg  [23:0] rank2_score_bcd,
    output reg  [23:0] rank3_score_bcd,
    output reg  [11:0] coin_bcd,
    output reg  [11:0] combo_bcd,
    output reg  [11:0] roulette_bcd
);
    localparam IDLE       = 3'd0;
    localparam WAIT_SCORE = 3'd1;
    localparam WAIT_HIGH  = 3'd2;
    localparam WAIT_RANK2 = 3'd3;
    localparam WAIT_RANK3 = 3'd4;
    localparam WAIT_COINS = 3'd5;
    localparam WAIT_COMBO = 3'd6;
    localparam WAIT_ROULETTE = 3'd7;

    reg [2:0] state;
    reg start;
    reg [19:0] binary;
    wire [23:0] converted;
    wire busy;
    wire done;

    bin2bcd_seq #(
        .BIN_BITS(20),
        .DIGITS(6),
        .COUNT_BITS(5)
    ) u_converter (
        .clk(clk),
        .resetn(resetn),
        .start(start),
        .binary(binary),
        .bcd(converted),
        .busy(busy),
        .done(done)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            state <= IDLE;
            start <= 1'b0;
            binary <= 20'd0;
            score_bcd <= 24'd0;
            high_score_bcd <= 24'd0;
            rank2_score_bcd <= 24'd0;
            rank3_score_bcd <= 24'd0;
            coin_bcd <= 12'd0;
            combo_bcd <= 12'd0;
            roulette_bcd <= 12'd0;
        end else begin
            start <= 1'b0;
            case (state)
                IDLE: if (frame_tick) begin
                    binary <= score;
                    start <= 1'b1;
                    state <= WAIT_SCORE;
                end
                WAIT_SCORE: if (done) begin
                    score_bcd <= converted;
                    binary <= high_score;
                    start <= 1'b1;
                    state <= WAIT_HIGH;
                end
                WAIT_HIGH: if (done) begin
                    high_score_bcd <= converted;
                    binary <= rank2_score;
                    start <= 1'b1;
                    state <= WAIT_RANK2;
                end
                WAIT_RANK2: if (done) begin
                    rank2_score_bcd <= converted;
                    binary <= rank3_score;
                    start <= 1'b1;
                    state <= WAIT_RANK3;
                end
                WAIT_RANK3: if (done) begin
                    rank3_score_bcd <= converted;
                    binary <= {8'd0, coins};
                    start <= 1'b1;
                    state <= WAIT_COINS;
                end
                WAIT_COINS: if (done) begin
                    coin_bcd <= converted[11:0];
                    binary <= {12'd0, combo_count};
                    start <= 1'b1;
                    state <= WAIT_COMBO;
                end
                WAIT_COMBO: if (done) begin
                    combo_bcd <= converted[11:0];
                    binary <= {12'd0, roulette_timer};
                    start <= 1'b1;
                    state <= WAIT_ROULETTE;
                end
                default: if (done) begin
                    roulette_bcd <= converted[11:0];
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule
