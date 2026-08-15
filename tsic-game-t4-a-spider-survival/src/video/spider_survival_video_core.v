`timescale 1ns/1ps

// Production video boundary shared by the FPGA top, exact frame tests, and
// full-spec Verilator shell.  Inputs are active-high debounced button levels;
// board polarity/synchronization belongs above this module.
module spider_survival_video_core #(
    parameter integer FPS = 60,
    parameter integer RUN_SECONDS = 60,
    parameter integer SPIDER_SECONDS = 12,
    parameter integer MAX_OBJ = 4
) (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_action,
    input  wire        btn_right,
    output wire [23:0] rgb,
    output wire        de,
    output wire        hsync_n,
    output wire        vsync_n,

    output wire        debug_frame_tick,
    output reg  [9:0]  debug_pixel_x,
    output reg  [9:0]  debug_pixel_y,
    output wire [1:0]  debug_game_state,
    output wire        debug_mode_spider,
    output wire [8:0]  debug_player_x,
    output wire [7:0]  debug_player_y,
    output wire [15:0] debug_score,
    output wire [6:0]  debug_time_left,
    output wire [2:0]  debug_health,
    output wire        debug_shield_on,
    output wire [3:0]  debug_hormone,
    output wire [5:0]  debug_combo,
    output wire [7:0]  debug_obstacle_count,
    output wire [1:0]  debug_aim_step,
    output wire [5:0]  debug_web_charge,
    output wire        debug_web_attached,
    output wire [8:0]  debug_anchor_x,
    output wire [7:0]  debug_anchor_y,
    output wire [6:0]  debug_spider_time
);
    wire [9:0] timing_x;
    wire [9:0] timing_y;
    wire timing_active;
    wire timing_hsync_n;
    wire timing_vsync_n;
    wire frame_tick;

    video_timing_640x480 u_timing (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(timing_x),
        .pixel_y(timing_y),
        .active(timing_active),
        .hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n),
        .frame_tick(frame_tick)
    );

    wire [1:0] game_state;
    wire mode_spider;
    wire [8:0] player_x;
    wire [7:0] player_y;
    wire [15:0] score;
    wire [6:0] time_left;
    wire [2:0] health;
    wire shield_on;
    wire [3:0] hormone;
    wire [5:0] combo;
    wire [7:0] obstacle_count;
    wire [1:0] aim_step;
    wire [5:0] web_charge;
    wire web_attached;
    wire [8:0] anchor_x;
    wire [7:0] anchor_y;
    wire [6:0] spider_time;
    wire [MAX_OBJ-1:0] obj_valid_bus;
    wire [MAX_OBJ*3-1:0] obj_kind_bus;
    wire [MAX_OBJ*9-1:0] obj_x_bus;
    wire [MAX_OBJ*8-1:0] obj_y_bus;
    wire hit_pulse;
    wire pickup_pulse;
    wire mode_pulse;

    spider_survival_state #(
        .FPS(FPS),
        .RUN_SECONDS(RUN_SECONDS),
        .SPIDER_SECONDS(SPIDER_SECONDS),
        .MAX_OBJ(MAX_OBJ)
    ) u_state (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(btn_left),
        .btn_action(btn_action),
        .btn_right(btn_right),
        .game_state(game_state),
        .mode_spider(mode_spider),
        .player_x(player_x),
        .player_y(player_y),
        .score(score),
        .time_left(time_left),
        .health(health),
        .shield_on(shield_on),
        .hormone(hormone),
        .combo(combo),
        .obstacle_count(obstacle_count),
        .aim_step(aim_step),
        .web_charge(web_charge),
        .web_attached(web_attached),
        .anchor_x(anchor_x),
        .anchor_y(anchor_y),
        .spider_time(spider_time),
        .obj_valid_bus(obj_valid_bus),
        .obj_kind_bus(obj_kind_bus),
        .obj_x_bus(obj_x_bus),
        .obj_y_bus(obj_y_bus),
        .hit_pulse(hit_pulse),
        .pickup_pulse(pickup_pulse),
        .mode_pulse(mode_pulse)
    );

    spider_renderer #(.MAX_OBJ(MAX_OBJ)) u_renderer (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(timing_x),
        .pixel_y(timing_y),
        .active(timing_active),
        .hsync_n_in(timing_hsync_n),
        .vsync_n_in(timing_vsync_n),
        .game_state(game_state),
        .mode_spider(mode_spider),
        .player_x(player_x),
        .player_y(player_y),
        .score(score),
        .time_left(time_left),
        .health(health),
        .shield_on(shield_on),
        .hormone(hormone),
        .combo(combo),
        .obstacle_count(obstacle_count),
        .aim_step(aim_step),
        .web_charge(web_charge),
        .web_attached(web_attached),
        .anchor_x(anchor_x),
        .anchor_y(anchor_y),
        .spider_time(spider_time),
        .obj_valid_bus(obj_valid_bus),
        .obj_kind_bus(obj_kind_bus),
        .obj_x_bus(obj_x_bus),
        .obj_y_bus(obj_y_bus),
        .hit_pulse(hit_pulse),
        .pickup_pulse(pickup_pulse),
        .mode_pulse(mode_pulse),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n)
    );

    // Renderer = layer, ROM/final-mux, and output stages. Delay raw timing
    // coordinates by the same three edges for exact SDL placement.
    reg [9:0] x_pipe;
    reg [9:0] y_pipe;
    reg [9:0] x_pipe_2;
    reg [9:0] y_pipe_2;
    always @(posedge clk) begin
        if (!resetn) begin
            x_pipe <= 0;
            y_pipe <= 0;
            x_pipe_2 <= 0;
            y_pipe_2 <= 0;
            debug_pixel_x <= 0;
            debug_pixel_y <= 0;
        end else begin
            x_pipe <= timing_x;
            y_pipe <= timing_y;
            x_pipe_2 <= x_pipe;
            y_pipe_2 <= y_pipe;
            debug_pixel_x <= x_pipe_2;
            debug_pixel_y <= y_pipe_2;
        end
    end

    assign debug_frame_tick = frame_tick;
    assign debug_game_state = game_state;
    assign debug_mode_spider = mode_spider;
    assign debug_player_x = player_x;
    assign debug_player_y = player_y;
    assign debug_score = score;
    assign debug_time_left = time_left;
    assign debug_health = health;
    assign debug_shield_on = shield_on;
    assign debug_hormone = hormone;
    assign debug_combo = combo;
    assign debug_obstacle_count = obstacle_count;
    assign debug_aim_step = aim_step;
    assign debug_web_charge = web_charge;
    assign debug_web_attached = web_attached;
    assign debug_anchor_x = anchor_x;
    assign debug_anchor_y = anchor_y;
    assign debug_spider_time = spider_time;
endmodule
