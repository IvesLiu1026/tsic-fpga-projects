`timescale 1ns / 1ps

module top (
    input  wire clk,
    input  wire resetn,
    // TSIC-HW-TN4K-5BTN physical order, left to right.
    input  wire btn_1, // HOLD
    input  wire btn_2, // HARD DROP
    input  wire btn_3, // LEFT
    input  wire btn_4, // ROTATE
    input  wire btn_5, // RIGHT
    output wire tmds_clk_n,
    output wire tmds_clk_p,
    output wire [2:0] tmds_d_n,
    output wire [2:0] tmds_d_p
);
    wire clk_pixel, clk_pixel_5x, pll_lock;
    wire pixel_resetn, serdes_resetn;
    wire left_sync, right_sync, drop_sync, rotate_sync, hold_sync;
    wire left_level, right_level, drop_level, rotate_level, hold_level;
    wire [4:0] button_levels;

    wire video_valid, video_ready, video_sof;
    wire [23:0] video_data;
    wire frame_tick;

    wire move_left, move_right, soft_drop, rotate_cw, hard_drop, hold_action;
    wire pause_toggle, start_restart;
    wire [1:0] das_setting, arr_setting, sdf_setting;

    wire [3:0] board_read_x;
    wire [4:0] board_read_y;
    wire [3:0] board_read_data;
    wire [2:0] current_piece, next_piece, game_state;
    wire [2:0] hold_piece;
    wire hold_valid, hold_used, blitz_mode;
    wire [7:0] time_seconds;
    wire [11:0] time_bcd;
    wire [1:0] current_rot;
    wire signed [4:0] current_x;
    wire signed [5:0] current_y, ghost_y;
    wire [19:0] clear_mask;
    wire [2:0] clear_phase;
    wire [22:0] score, high_score;
    wire [9:0] lines;
    wire [6:0] level;
    wire [4:0] combo;
    wire b2b;
    wire [27:0] score_bcd, high_bcd;
    wire [11:0] lines_bcd;
    wire [7:0] level_bcd;

    Gowin_CLKDIV u_clkdiv (
        .clkout(clk_pixel), .hclkin(clk_pixel_5x), .resetn(pll_lock)
    );
    Gowin_PLLVR u_pll (
        .clkout(clk_pixel_5x), .lock(pll_lock), .clkin(clk)
    );

    reset_sync u_pixel_reset (
        .clk(clk_pixel), .ext_reset(resetn & pll_lock), .resetn(pixel_resetn)
    );
    reset_sync u_serdes_reset (
        .clk(clk_pixel_5x), .ext_reset(resetn & pll_lock), .resetn(serdes_resetn)
    );

    ff_sync u_hold_sync   (.clk(clk_pixel), .resetn(pixel_resetn), .in(btn_1), .out(hold_sync));
    ff_sync u_drop_sync   (.clk(clk_pixel), .resetn(pixel_resetn), .in(btn_2), .out(drop_sync));
    ff_sync u_left_sync   (.clk(clk_pixel), .resetn(pixel_resetn), .in(btn_3), .out(left_sync));
    ff_sync u_rotate_sync (.clk(clk_pixel), .resetn(pixel_resetn), .in(btn_4), .out(rotate_sync));
    ff_sync u_right_sync  (.clk(clk_pixel), .resetn(pixel_resetn), .in(btn_5), .out(right_sync));

    frame_debounce5 u_buttons (
        .clk(clk_pixel), .resetn(pixel_resetn), .frame_tick(frame_tick),
        .raw_pressed({~right_sync, ~rotate_sync, ~left_sync, ~drop_sync, ~hold_sync}),
        .pressed(button_levels)
    );
    assign hold_level   = button_levels[0];
    assign drop_level   = button_levels[1];
    assign left_level   = button_levels[2];
    assign rotate_level = button_levels[3];
    assign right_level  = button_levels[4];

    input_mapper u_input (
        .clk(clk_pixel), .resetn(pixel_resetn), .frame_tick(frame_tick),
        .config_mode(game_state == 3'd0),
        .left_held(left_level), .right_held(right_level),
        .drop_held(drop_level), .rotate_held(rotate_level), .hold_held(hold_level),
        .move_left(move_left), .move_right(move_right), .soft_drop(soft_drop),
        .rotate_cw(rotate_cw), .hard_drop(hard_drop),
        .hold_action(hold_action), .pause_toggle(pause_toggle), .start_restart(start_restart),
        .das_setting(das_setting), .arr_setting(arr_setting), .sdf_setting(sdf_setting)
    );

    // The dedicated BTN2 hard-drop pulse is reconstructed as simultaneous
    // rotate+drop for the compact game-core interface. BTN3+BTN5 is soft drop.
    tetris_core u_game (
        .clk(clk_pixel), .reset_n(pixel_resetn), .frame_tick(frame_tick),
        .action_left(move_left | pause_toggle),
        .action_right(move_right | pause_toggle),
        .action_rotate(rotate_cw | hard_drop),
        .action_drop(soft_drop | hard_drop | start_restart),
        .action_hold(hold_action),
        .board_flat(),
        .board_read_x(board_read_x), .board_read_y(board_read_y),
        .board_read_data(board_read_data),
        .current_piece(current_piece), .current_rot(current_rot),
        .current_x(current_x), .current_y(current_y), .ghost_y(ghost_y),
        .next_piece(next_piece), .state(game_state),
        .hold_piece(hold_piece), .hold_valid(hold_valid), .hold_used(hold_used),
        .blitz_mode(blitz_mode), .time_seconds(time_seconds), .time_bcd(time_bcd),
        .clear_mask(clear_mask), .clear_phase(clear_phase),
        .score(score), .high_score(high_score), .lines(lines), .level(level),
        .combo(combo), .b2b(b2b),
        .score_bcd(score_bcd), .high_bcd(high_bcd),
        .lines_bcd(lines_bcd), .level_bcd(level_bcd)
    );

    tetris_video u_video (
        .clk(clk_pixel), .resetn(pixel_resetn),
        .board_read_x(board_read_x), .board_read_y(board_read_y),
        .board_read_data(board_read_data),
        .current_piece(current_piece),
        .current_rot(current_rot), .current_x(current_x), .current_y(current_y),
        .ghost_y(ghost_y), .next_piece(next_piece), .state(game_state),
        .hold_piece(hold_piece), .hold_valid(hold_valid), .hold_used(hold_used),
        .blitz_mode(blitz_mode), .time_bcd(time_bcd),
        .das_setting(das_setting), .arr_setting(arr_setting), .sdf_setting(sdf_setting),
        .clear_mask(clear_mask), .clear_phase(clear_phase),
        .score_bcd(score_bcd), .high_bcd(high_bcd),
        .lines_bcd(lines_bcd), .level_bcd(level_bcd),
        .frame_tick(frame_tick),
        .out_axis_tvalid(video_valid), .out_axis_tready(video_ready),
        .out_axis_tdata(video_data), .out_axis_tuser(video_sof)
    );

    svo_hdmi #(.SVO_MODE("640x480V")) u_hdmi (
        .resetn(pixel_resetn), .resetn_5x(serdes_resetn),
        .clk_pixel(clk_pixel), .clk_5x_pixel(clk_pixel_5x), .locked(pll_lock),
        .in_axis_tvalid(video_valid), .in_axis_tready(video_ready),
        .in_axis_tdata(video_data), .in_axis_tuser(video_sof),
        .tmds_clk_n(tmds_clk_n), .tmds_clk_p(tmds_clk_p),
        .tmds_d_n(tmds_d_n), .tmds_d_p(tmds_d_p)
    );
endmodule
