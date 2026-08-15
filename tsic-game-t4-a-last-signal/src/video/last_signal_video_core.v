`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

// Production RTL boundary shared by the board top and both Verilator modes.
// Button inputs are active-high debounced levels.  The input mapper preserves
// taps between frame ticks and emits one frame-safe pulse per action.
module last_signal_video_core (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_action,
    input  wire        btn_right,
    output wire [23:0] rgb,
    output reg         de,
    output reg         hsync_n,
    output reg         vsync_n,

    output wire        debug_frame_tick,
    output wire [1:0]  debug_state,
    output wire [1:0]  debug_player_lane,
    output wire [1:0]  debug_health,
    output wire [1:0]  debug_prompt_kind,
    output wire [2:0]  debug_prompt_slot,
    output wire [1:0]  debug_relay_count,
    output wire [23:0] debug_score,
    output reg  [9:0]  debug_pixel_x,
    output reg  [9:0]  debug_pixel_y
);
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire timing_active;
    wire timing_hsync_n;
    wire timing_vsync_n;
    wire frame_tick;

    video_timing_640x480 u_timing (
        .clk(clk),
        .resetn(resetn),
        .x(pixel_x),
        .y(pixel_y),
        .active(timing_active),
        .hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n),
        .frame_tick(frame_tick)
    );

    wire left_press;
    wire action_press;
    wire right_press;
    last_signal_input_mapper u_input_mapper (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .left_level(btn_left),
        .action_level(btn_action),
        .right_level(btn_right),
        .left_press(left_press),
        .action_press(action_press),
        .right_press(right_press)
    );

    wire [1:0] state;
    wire [1:0] player_lane;
    wire [5:0] jump_timer;
    wire [1:0] health;
    wire [6:0] invuln;
    wire [4:0] hit_flash;
    wire [4:0] action_flash;
    wire [1:0] prompt_kind;
    wire [2:0] prompt_slot;
    wire [3:0] chain;
    wire [23:0] score;
    wire [23:0] high_score;
    wire [15:0] run_frames;
    wire [1:0] relay_count;
    wire [9:0] scroll;
    wire signed [5:0] curve;
    wire [`LS_ROWS-1:0] row_valid;
    wire [`LS_ROWS*8-1:0] row_depth;
    wire [`LS_ROWS*8-1:0] row_y;
    wire [`LS_ROWS*8-1:0] row_spread;
    wire [`LS_ROWS*3-1:0] row_obstacle;
    wire [`LS_ROWS*3-1:0] row_pickup;
    wire [`LS_ROWS*2-1:0] row_kind;
    wire [`LS_ROWS-1:0] row_switched;
    wire [`LS_ROWS*4-1:0] row_scale;

    last_signal_state u_state (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .left_press(left_press),
        .action_press(action_press),
        .right_press(right_press),
        .state(state),
        .player_lane(player_lane),
        .jump_timer(jump_timer),
        .health(health),
        .invuln(invuln),
        .hit_flash(hit_flash),
        .action_flash(action_flash),
        .prompt_kind(prompt_kind),
        .prompt_slot(prompt_slot),
        .chain(chain),
        .score(score),
        .high_score(high_score),
        .run_frames(run_frames),
        .relay_count(relay_count),
        .scroll(scroll),
        .curve(curve),
        .row_valid_bus(row_valid),
        .row_depth_bus(row_depth),
        .row_obstacle_bus(row_obstacle),
        .row_pickup_bus(row_pickup),
        .row_kind_bus(row_kind),
        .row_switched_bus(row_switched),
        .row_y_bus(row_y),
        .row_spread_bus(row_spread),
        .row_scale_bus(row_scale)
    );

    wire [23:0] renderer_rgb;
    last_signal_renderer u_renderer (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .state(state),
        .player_lane(player_lane),
        .jump_timer(jump_timer),
        .health(health),
        .invuln_timer(invuln),
        .hit_flash(hit_flash),
        .action_flash(action_flash),
        .prompt_kind(prompt_kind),
        .prompt_slot(prompt_slot),
        .score(score),
        .high_score(high_score),
        .run_frames(run_frames),
        .relay_count(relay_count),
        .scroll(scroll),
        .curve(curve),
        .row_valid_bus(row_valid),
        .row_depth_bus(row_depth),
        .row_y_bus(row_y),
        .row_spread_bus(row_spread),
        .row_obstacle_bus(row_obstacle),
        .row_pickup_bus(row_pickup),
        .row_kind_bus(row_kind),
        .row_switched_bus(row_switched),
        .row_scale_bus(row_scale),
        .rgb(renderer_rgb)
    );

    // World, object, UI/glyph metadata, and palette are four registered
    // renderer stages.  Delay video metadata by the matching three edges plus
    // this output register; debug coordinates are aligned with rgb/de so SDL
    // never has to infer the pipeline latency.
    reg [2:0] de_pipe;
    reg [2:0] hsync_pipe;
    reg [2:0] vsync_pipe;
    reg [9:0] x_pipe0, x_pipe1, x_pipe2;
    reg [9:0] y_pipe0, y_pipe1, y_pipe2;
    always @(posedge clk) begin
        if (!resetn) begin
            de_pipe <= 3'b000;
            hsync_pipe <= 3'b111;
            vsync_pipe <= 3'b111;
            de <= 1'b0;
            hsync_n <= 1'b1;
            vsync_n <= 1'b1;
            x_pipe0 <= 0;
            x_pipe1 <= 0;
            x_pipe2 <= 0;
            y_pipe0 <= 0;
            y_pipe1 <= 0;
            y_pipe2 <= 0;
            debug_pixel_x <= 0;
            debug_pixel_y <= 0;
        end else begin
            de_pipe <= {de_pipe[1:0], timing_active};
            hsync_pipe <= {hsync_pipe[1:0], timing_hsync_n};
            vsync_pipe <= {vsync_pipe[1:0], timing_vsync_n};
            de <= de_pipe[2];
            hsync_n <= hsync_pipe[2];
            vsync_n <= vsync_pipe[2];

            x_pipe0 <= pixel_x;
            x_pipe1 <= x_pipe0;
            x_pipe2 <= x_pipe1;
            debug_pixel_x <= x_pipe2;
            y_pipe0 <= pixel_y;
            y_pipe1 <= y_pipe0;
            y_pipe2 <= y_pipe1;
            debug_pixel_y <= y_pipe2;
        end
    end

    assign rgb = de ? renderer_rgb : 24'h000000;
    assign debug_frame_tick = frame_tick;
    assign debug_state = state;
    assign debug_player_lane = player_lane;
    assign debug_health = health;
    assign debug_prompt_kind = prompt_kind;
    assign debug_prompt_slot = prompt_slot;
    assign debug_relay_count = relay_count;
    assign debug_score = score;

    // Keep graybox-only state visible to synthesis diagnostics even before the
    // final HUD uses chain explicitly.
    wire _unused_ok = &{1'b0, chain};
endmodule
