`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

// Simulation-only top for interactive play.
//
// The production board renders each 320x240 logical pixel as a 2x2 block in
// exact 640x480 timing. For desktop interaction, rendering one representative
// pixel from each block preserves the same state, ROM and renderer output while
// avoiding the duplicated pixels and most HDMI blanking cycles.
module coinfall_fast_sim_top (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_left,
    input  wire       btn_right,
    input  wire       btn_jump,
    input  wire       btn_slide,
    input  wire       btn_magnet,
    output wire [23:0] rgb,
    output reg        pixel_valid
);
    localparam [1:0] PH_FRAME     = 2'd0;
    localparam [1:0] PH_SCAN_INIT = 2'd1;
    localparam [1:0] PH_SCAN_SLOT = 2'd2;
    localparam [1:0] PH_ACTIVE    = 2'd3;

    reg [1:0] phase;
    reg [7:0] logical_y;
    reg [8:0] logical_x;
    reg [2:0] scan_slot;

    wire frame_tick = phase == PH_FRAME;
    wire source_valid = phase == PH_ACTIVE;
    wire [9:0] scan_y = logical_y == 0
        ? 10'd524
        : {1'b0, logical_y, 1'b0} - 10'd1;
    wire [9:0] pixel_x =
        phase == PH_SCAN_INIT ? 10'd640 :
        phase == PH_SCAN_SLOT ? 10'd641 + {7'd0, scan_slot} :
        phase == PH_ACTIVE ? {logical_x, 1'b0} :
        10'd0;
    wire [9:0] pixel_y =
        phase == PH_ACTIVE ? {1'b0, logical_y, 1'b0} :
        phase == PH_FRAME ? 10'd0 : scan_y;

    always @(posedge clk) begin
        if (!resetn) begin
            phase <= PH_FRAME;
            logical_y <= 0;
            logical_x <= 0;
            scan_slot <= 0;
        end else begin
            case (phase)
                PH_FRAME: begin
                    logical_y <= 0;
                    logical_x <= 0;
                    scan_slot <= 0;
                    phase <= PH_SCAN_INIT;
                end
                PH_SCAN_INIT: begin
                    scan_slot <= 0;
                    phase <= PH_SCAN_SLOT;
                end
                PH_SCAN_SLOT: begin
                    if (scan_slot == 3'd7) begin
                        logical_x <= 0;
                        phase <= PH_ACTIVE;
                    end else begin
                        scan_slot <= scan_slot + 1'b1;
                    end
                end
                default: begin
                    if (logical_x == 9'd319) begin
                        logical_x <= 0;
                        if (logical_y == 8'd239) begin
                            logical_y <= 0;
                            phase <= PH_FRAME;
                        end else begin
                            logical_y <= logical_y + 1'b1;
                            phase <= PH_SCAN_INIT;
                        end
                    end else begin
                        logical_x <= logical_x + 1'b1;
                    end
                end
            endcase
        end
    end

    wire [1:0] state;
    wire [15:0] frame_id;
    wire [8:0] player_x;
    wire [11:0] player_y_q4;
    wire signed [8:0] player_vy_q4;
    wire [1:0] jump_count;
    wire [5:0] slide_timer;
    wire [6:0] inv_timer;
    wire [8:0] flight_timer;
    wire [7:0] penalty_timer;
    wire [1:0] penalty_kind;
    wire [6:0] energy;
    wire [6:0] magnet_meter;
    wire magnet_on;
    wire [6:0] combo;
    wire [19:0] score;
    wire [19:0] high_score;
    wire [19:0] rank2_score;
    wire [19:0] rank3_score;
    wire [11:0] coin_total;
    wire [15:0] travel;
    wire [9:0] scroll;
    wire [2:0] speed;
    wire signed [1:0] wind;
    wire [`CF_DROP_SLOTS-1:0] drop_valid;
    wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus;
    wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus;
    wire [`CF_DROP_SLOTS*3-1:0] drop_type_bus;
    wire obstacle_active;
    wire [8:0] obstacle_x;
    wire [1:0] obstacle_type;
    wire [4:0] collect_flash;
    wire [4:0] hit_flash;

    coinfall_state u_state (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(btn_left),
        .btn_right(btn_right),
        .btn_jump(btn_jump),
        .btn_slide(btn_slide),
        .btn_magnet(btn_magnet),
        .state(state),
        .frame_id(frame_id),
        .player_x(player_x),
        .player_y_q4(player_y_q4),
        .player_vy_q4(player_vy_q4),
        .jump_count(jump_count),
        .slide_timer(slide_timer),
        .inv_timer(inv_timer),
        .flight_timer(flight_timer),
        .penalty_timer(penalty_timer),
        .penalty_kind(penalty_kind),
        .energy(energy),
        .magnet_meter(magnet_meter),
        .magnet_on(magnet_on),
        .combo(combo),
        .score(score),
        .high_score(high_score),
        .rank2_score(rank2_score),
        .rank3_score(rank3_score),
        .coin_total(coin_total),
        .travel(travel),
        .scroll(scroll),
        .speed(speed),
        .wind(wind),
        .drop_valid(drop_valid),
        .drop_x_bus(drop_x_bus),
        .drop_y_bus(drop_y_bus),
        .drop_type_bus(drop_type_bus),
        .obstacle_active(obstacle_active),
        .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .collect_flash(collect_flash),
        .hit_flash(hit_flash)
    );

    wire [23:0] score_bcd;
    wire [23:0] high_score_bcd;
    wire [23:0] rank2_score_bcd;
    wire [23:0] rank3_score_bcd;
    wire [11:0] coin_bcd;
    coinfall_bcd_display u_bcd (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .score(score),
        .high_score(high_score),
        .rank2_score(rank2_score),
        .rank3_score(rank3_score),
        .coins(coin_total),
        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd),
        .coin_bcd(coin_bcd)
    );

    coinfall_renderer u_renderer (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .state(state),
        .frame_id(frame_id),
        .player_x(player_x),
        .player_y_q4(player_y_q4),
        .player_vy_q4(player_vy_q4),
        .jump_count(jump_count),
        .slide_timer(slide_timer),
        .inv_timer(inv_timer),
        .flight_timer(flight_timer),
        .penalty_timer(penalty_timer),
        .penalty_kind(penalty_kind),
        .energy(energy),
        .magnet_meter(magnet_meter),
        .magnet_on(magnet_on),
        .combo(combo),
        .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd),
        .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd),
        .coin_bcd(coin_bcd),
        .scroll(scroll),
        .drop_valid(drop_valid),
        .drop_x_bus(drop_x_bus),
        .drop_y_bus(drop_y_bus),
        .drop_type_bus(drop_type_bus),
        .obstacle_active(obstacle_active),
        .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .collect_flash(collect_flash),
        .hit_flash(hit_flash),
        .rgb(rgb)
    );

    reg valid_d1;
    reg valid_d2;
    always @(posedge clk) begin
        if (!resetn) begin
            valid_d1 <= 0;
            valid_d2 <= 0;
            pixel_valid <= 0;
        end else begin
            valid_d1 <= source_valid;
            valid_d2 <= valid_d1;
            pixel_valid <= valid_d2;
        end
    end
endmodule
