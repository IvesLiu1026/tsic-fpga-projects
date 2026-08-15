`timescale 1ns/1ps

// Cycle-accurate pixel-domain virtual-board wrapper.
//
// This intentionally instantiates the same reset release, two-flop button
// synchronizers, 4 ms debounce, three-button adapter and production video core
// used below top.v's Gowin PLL.  One simulation clock edge represents one
// nominal 25.2 MHz pixel-clock edge, including every 800x525 blanking cycle.
//
// The Gowin PLL/CLKDIV analog behavior, 126 MHz OSER10/TMDS serializer,
// differential pins, cable/display lock and USB-JTAG remain outside this
// pixel-domain model.  Those boundaries are covered by P&R and later hardware.
module bit_nut_full_spec_sim_top (
    input  wire        clk,
    input  wire        resetn,
    // SDL exposes "pressed high"; these are inverted below to model the
    // board's real active-low raw pins before synchronization/debounce.
    input  wire        btn_1,
    input  wire        btn_2,
    input  wire        btn_3,

    output wire [23:0] rgb,
    output wire        pixel_valid,
    output wire [1:0]  debug_mode,
    output wire [1:0]  debug_hp,
    output wire [6:0]  debug_risk,
    output wire [19:0] debug_score,
    output wire [6:0]  debug_seconds,
    output wire        debug_chord_active,
    output wire [5:0]  debug_chord_frames,
    output wire        debug_bank_event,
    output wire        debug_menu_event,

    output wire        debug_resetn_pixel,
    output wire [2:0]  debug_frontend_pressed,
    output wire        debug_frame_tick,
    output wire        debug_hsync_n,
    output wire        debug_vsync_n,
    output wire [9:0]  debug_pixel_x,
    output wire [9:0]  debug_pixel_y,
    output wire [1:0]  debug_jump_stage,
    output wire        debug_on_surface,
    output wire [7:0]  debug_player_y,
    output wire [10:0] debug_player_vy_q4
);
    // In hardware ext_resetn is additionally gated by pll_lock.  Full-spec
    // simulation treats the digital PLL lock as asserted and models the exact
    // four-cycle synchronous release used by the pixel domain.
    wire resetn_pixel;
    reset_sync u_reset_pixel (
        .clk(clk),
        .ext_resetn(resetn),
        .resetn(resetn_pixel)
    );
    assign debug_resetn_pixel = resetn_pixel;

    wire [2:0] raw_pin_n = {~btn_3, ~btn_2, ~btn_1};
    wire [2:0] button_sync;
    ff_sync u_btn_1 (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[0]), .sync_out(button_sync[0])
    );
    ff_sync u_btn_2 (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[1]), .sync_out(button_sync[1])
    );
    ff_sync u_btn_3 (
        .clk(clk), .resetn(resetn_pixel),
        .async_in(raw_pin_n[2]), .sync_out(button_sync[2])
    );

    wire [4:0] button_pressed;
    debounce5 u_debounce (
        .clk(clk),
        .resetn(resetn_pixel),
        .pin_n({2'b11, button_sync}),
        .pressed(button_pressed)
    );
    assign debug_frontend_pressed = button_pressed[2:0];

    wire move_left;
    wire move_right;
    wire jump;
    wire bank;
    wire menu;
    wire frame_tick;
    bit_nut_three_button_adapter u_input (
        .clk(clk),
        .resetn(resetn_pixel),
        .frame_tick(frame_tick),
        .btn_1_pressed(button_pressed[0]),
        .btn_2_pressed(button_pressed[1]),
        .btn_3_pressed(button_pressed[2]),
        .left(move_left),
        .right(move_right),
        .jump(jump),
        .bank(bank),
        .menu(menu),
        .chord_active_out(debug_chord_active),
        .chord_frames_out(debug_chord_frames)
    );
    assign debug_bank_event = bank;
    assign debug_menu_event = menu;

    wire de;
    bit_nut_video_core u_game (
        .clk(clk),
        .resetn(resetn_pixel),
        .btn_left(move_left),
        .btn_right(move_right),
        .btn_jump(jump),
        .btn_bank(bank),
        .btn_menu(menu),
        .rgb(rgb),
        .de(de),
        .hsync_n(debug_hsync_n),
        .vsync_n(debug_vsync_n),
        .frame_tick_out(frame_tick),
        .debug_mode(debug_mode),
        .debug_hp(debug_hp),
        .debug_risk(debug_risk),
        .debug_score(debug_score),
        .debug_seconds(debug_seconds)
    );

    assign pixel_valid = de;
    assign debug_frame_tick = frame_tick && resetn_pixel;

    // Simulation-only observability.  These hierarchical taps do not modify
    // production modules or the synthesized hardware hierarchy.
    assign debug_pixel_x = u_game.pixel_x;
    assign debug_pixel_y = u_game.pixel_y;
    assign debug_jump_stage = u_game.jump_stage;
    assign debug_on_surface = u_game.u_state.on_surface;
    assign debug_player_y = u_game.player_y;
    assign debug_player_vy_q4 = u_game.u_state.player_vy_q4;
endmodule
