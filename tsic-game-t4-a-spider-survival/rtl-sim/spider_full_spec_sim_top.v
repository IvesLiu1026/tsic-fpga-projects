`timescale 1ns/1ps

// Exact board-facing shell: active-low virtual pins, per-pin synchronizers,
// production 4 ms debounce, exact 800x525 raster, state, sprite ROM, renderer.
module spider_full_spec_sim_top (
    input  wire        clk,
    input  wire        ext_resetn,
    input  wire        btn_left_pressed,
    input  wire        btn_action_pressed,
    input  wire        btn_right_pressed,
    output wire [23:0] out_rgb,
    output wire        out_valid,
    output wire [9:0]  out_x,
    output wire [9:0]  out_y,
    output wire        frame_tick_out,
    output wire [1:0]  debug_game_state,
    output wire        debug_mode_spider,
    output wire [8:0]  debug_player_x,
    output wire [7:0]  debug_player_y,
    output wire [15:0] debug_score,
    output wire [2:0]  debug_health,
    output wire [5:0]  debug_web_charge,
    output wire        debug_web_attached
);
    wire resetn;
    reset_sync u_reset(.clk(clk),.ext_resetn(ext_resetn),.resetn(resetn));

    wire left_pin_n = ~btn_left_pressed;
    wire action_pin_n = ~btn_action_pressed;
    wire right_pin_n = ~btn_right_pressed;
    wire left_sync_n, action_sync_n, right_sync_n;
    ff_sync u_left(.clk(clk),.resetn(resetn),.async_in(left_pin_n),.sync_out(left_sync_n));
    ff_sync u_action(.clk(clk),.resetn(resetn),.async_in(action_pin_n),.sync_out(action_sync_n));
    ff_sync u_right(.clk(clk),.resetn(resetn),.async_in(right_pin_n),.sync_out(right_sync_n));

    wire [2:0] pressed;
    debounce3 u_debounce (
        .clk(clk),.resetn(resetn),
        .pin_n({right_sync_n,action_sync_n,left_sync_n}),
        .pressed(pressed)
    );

    wire [6:0] unused_time;
    wire unused_shield;
    wire [3:0] unused_hormone;
    wire [5:0] unused_combo;
    wire [7:0] unused_obstacles;
    wire [1:0] unused_aim;
    wire [8:0] unused_anchor_x;
    wire [7:0] unused_anchor_y;
    wire [6:0] unused_spider_time;
    spider_survival_video_core u_core (
        .clk(clk),.resetn(resetn),
        .btn_left(pressed[0]),.btn_action(pressed[1]),.btn_right(pressed[2]),
        .rgb(out_rgb),.de(out_valid),.hsync_n(),.vsync_n(),
        .debug_frame_tick(frame_tick_out),.debug_pixel_x(out_x),.debug_pixel_y(out_y),
        .debug_game_state(debug_game_state),.debug_mode_spider(debug_mode_spider),
        .debug_player_x(debug_player_x),.debug_player_y(debug_player_y),
        .debug_score(debug_score),.debug_time_left(unused_time),
        .debug_health(debug_health),.debug_shield_on(unused_shield),
        .debug_hormone(unused_hormone),.debug_combo(unused_combo),
        .debug_obstacle_count(unused_obstacles),.debug_aim_step(unused_aim),
        .debug_web_charge(debug_web_charge),.debug_web_attached(debug_web_attached),
        .debug_anchor_x(unused_anchor_x),.debug_anchor_y(unused_anchor_y),
        .debug_spider_time(unused_spider_time)
    );
endmodule
