`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module coinfall_video_core (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_left,
    input  wire       btn_right,
    input  wire       btn_jump,
    input  wire       btn_slide,
    input  wire       btn_magnet,
    output wire [23:0] rgb,
    output reg        de,
    output reg        hsync_n,
    output reg        vsync_n
);
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire timing_active;
    wire timing_hsync_n;
    wire timing_vsync_n;
    wire frame_tick;

    coinfall_video_timing_640x480 u_timing (
        .clk(clk),
        .resetn(resetn),
        .x(pixel_x),
        .y(pixel_y),
        .active(timing_active),
        .hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n),
        .frame_tick(frame_tick)
    );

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

    // Renderer stages: source register, scene/ROM register, RGB register.
    reg de_d1, de_d2;
    reg hsync_d1, hsync_d2;
    reg vsync_d1, vsync_d2;
    always @(posedge clk) begin
        if (!resetn) begin
            de_d1 <= 0;
            de_d2 <= 0;
            de <= 0;
            hsync_d1 <= 1;
            hsync_d2 <= 1;
            hsync_n <= 1;
            vsync_d1 <= 1;
            vsync_d2 <= 1;
            vsync_n <= 1;
        end else begin
            de_d1 <= timing_active;
            de_d2 <= de_d1;
            de <= de_d2;
            hsync_d1 <= timing_hsync_n;
            hsync_d2 <= hsync_d1;
            hsync_n <= hsync_d2;
            vsync_d1 <= timing_vsync_n;
            vsync_d2 <= vsync_d1;
            vsync_n <= vsync_d2;
        end
    end
endmodule
