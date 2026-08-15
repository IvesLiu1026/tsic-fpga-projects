`timescale 1ns/1ps

// Cycle-accurate pixel-domain virtual board.  A simulation edge represents
// one 25.2 MHz edge including all 800x525 blanking cycles.  Inputs are pressed
// high for SDL convenience, then pass through the same active-low pin,
// synchronizer, shared debounce, and reset-release path as the physical top.
module last_signal_full_spec_sim_top (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_action,
    input  wire        btn_right,
    output wire [23:0] rgb,
    output wire        pixel_valid,
    output wire        debug_frame_tick,
    output wire [1:0]  debug_state,
    output wire [1:0]  debug_lane,
    output wire [1:0]  debug_health,
    output wire [1:0]  debug_prompt,
    output wire [23:0] debug_score,
    output wire [1:0]  debug_relay_count,
    output wire        debug_hsync_n,
    output wire        debug_vsync_n,
    output wire [9:0]  debug_pixel_x,
    output wire [9:0]  debug_pixel_y,
    output wire [2:0]  debug_frontend_pressed,
    output wire        debug_resetn_pixel
);
    wire resetn_pixel;
    reset_sync u_reset_pixel (
        .clk(clk),
        .ext_resetn(resetn),
        .resetn(resetn_pixel)
    );
    assign debug_resetn_pixel = resetn_pixel;

    wire [2:0] raw_pin_n = {~btn_right, ~btn_action, ~btn_left};
    wire [2:0] pin_sync_n;
    ff_sync u_left_sync (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[0]), .sync_out(pin_sync_n[0])
    );
    ff_sync u_action_sync (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[1]), .sync_out(pin_sync_n[1])
    );
    ff_sync u_right_sync (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[2]), .sync_out(pin_sync_n[2])
    );

    wire [2:0] pressed;
    debounce3 u_debounce (
        .clk(clk),
        .resetn(resetn_pixel),
        .pin_n(pin_sync_n),
        .pressed(pressed)
    );
    assign debug_frontend_pressed = pressed;

    wire [2:0] prompt_slot_unused;
    wire [23:0] score;
    wire [9:0] core_x;
    wire [9:0] core_y;
    last_signal_video_core u_game (
        .clk(clk),
        .resetn(resetn_pixel),
        .btn_left(pressed[0]),
        .btn_action(pressed[1]),
        .btn_right(pressed[2]),
        .rgb(rgb),
        .de(pixel_valid),
        .hsync_n(debug_hsync_n),
        .vsync_n(debug_vsync_n),
        .debug_frame_tick(debug_frame_tick),
        .debug_state(debug_state),
        .debug_player_lane(debug_lane),
        .debug_health(debug_health),
        .debug_prompt_kind(debug_prompt),
        .debug_prompt_slot(prompt_slot_unused),
        .debug_score(score),
        .debug_relay_count(debug_relay_count),
        .debug_pixel_x(core_x),
        .debug_pixel_y(core_y)
    );
    assign debug_score = score;
    assign debug_pixel_x = core_x;
    assign debug_pixel_y = core_y;
endmodule
