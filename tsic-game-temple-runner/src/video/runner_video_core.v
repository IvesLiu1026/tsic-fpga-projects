`timescale 1ns/1ps
`include "game/runner_defs.vh"

module runner_video_core (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_left,
    input  wire       btn_right,
    input  wire       btn_jump,
    input  wire       btn_slide,
    input  wire       btn_phase,
    output wire [23:0] rgb,
    output reg        de,
    output reg        hsync_n,
    output reg        vsync_n
);
    wire [9:0] pixel_x;
    wire [8:0] pixel_y;
    wire timing_active, timing_hsync_n, timing_vsync_n, frame_tick;

    video_timing_640x480 u_timing (
        .clk(clk), .resetn(resetn), .x(pixel_x), .y(pixel_y),
        .active(timing_active), .hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n), .frame_tick(frame_tick)
    );

    wire [1:0] state;
    wire [1:0] player_lane;
    wire [5:0] jump_timer, slide_timer, invuln_timer;
    wire [1:0] health;
    wire [4:0] hit_flash;
    wire [4:0] phase_timer;
    wire [4:0] phase_energy;
    wire [3:0] collect_flash, combo;
    wire [23:0] score, high_score;
    wire [27:0] score_bcd, high_score_bcd;
    wire [9:0] speed_fp, scroll;
    wire signed [5:0] curve;
    wire [`RUNNER_ROWS-1:0] row_valid;
    wire [`RUNNER_ROWS*8-1:0] row_depth, row_y, row_spread;
    wire [`RUNNER_ROWS*3-1:0] row_coin, row_obstacle;
    wire [`RUNNER_ROWS-1:0] row_kind;
    wire [`RUNNER_ROWS*4-1:0] row_scale;

    runner_state u_state (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .btn_left(btn_left), .btn_right(btn_right), .btn_jump(btn_jump), .btn_slide(btn_slide),
        .btn_phase(btn_phase),
        .state(state), .player_lane(player_lane), .jump_timer(jump_timer),
        .slide_timer(slide_timer), .health(health), .invuln_timer(invuln_timer),
        .hit_flash(hit_flash), .collect_flash(collect_flash),
        .phase_timer(phase_timer), .phase_energy(phase_energy), .combo(combo),
        .score(score), .high_score(high_score), .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd), .speed_fp(speed_fp), .scroll(scroll), .curve(curve),
        .row_valid_bus(row_valid), .row_depth_bus(row_depth), .row_coin_bus(row_coin),
        .row_obstacle_bus(row_obstacle), .row_kind_bus(row_kind), .row_y_bus(row_y),
        .row_spread_bus(row_spread), .row_scale_bus(row_scale)
    );

    runner_renderer u_renderer (
        .clk(clk), .resetn(resetn), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .state(state), .player_lane(player_lane), .jump_timer(jump_timer),
        .slide_timer(slide_timer), .health(health), .invuln_timer(invuln_timer),
        .hit_flash(hit_flash), .collect_flash(collect_flash),
        .phase_timer(phase_timer), .phase_energy(phase_energy), .combo(combo),
        .score_bcd(score_bcd), .high_score_bcd(high_score_bcd), .scroll(scroll), .curve(curve),
        .row_valid_bus(row_valid), .row_coin_bus(row_coin), .row_obstacle_bus(row_obstacle),
        .row_kind_bus(row_kind), .row_y_bus(row_y), .row_spread_bus(row_spread),
        .row_scale_bus(row_scale), .rgb(rgb)
    );

    // World, scene, UI decode, and glyph/palette form a four-register pipeline.
    reg [2:0] de_pipe, hsync_pipe, vsync_pipe;
    always @(posedge clk) begin
        if (!resetn) begin
            de_pipe <= 3'b000;
            hsync_pipe <= 3'b111;
            vsync_pipe <= 3'b111;
            de      <= 1'b0;
            hsync_n <= 1'b1;
            vsync_n <= 1'b1;
        end else begin
            de_pipe <= {de_pipe[1:0], timing_active};
            hsync_pipe <= {hsync_pipe[1:0], timing_hsync_n};
            vsync_pipe <= {vsync_pipe[1:0], timing_vsync_n};
            de      <= de_pipe[2];
            hsync_n <= hsync_pipe[2];
            vsync_n <= vsync_pipe[2];
        end
    end
endmodule
