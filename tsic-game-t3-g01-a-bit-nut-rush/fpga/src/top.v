`timescale 1ns/1ps

module top (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_1,
    input  wire       btn_2,
    input  wire       btn_3,
    output wire       tmds_clk_n,
    output wire       tmds_clk_p,
    output wire [2:0] tmds_d_n,
    output wire [2:0] tmds_d_p
);
    wire clk_pixel;
    wire clk_5x;
    wire pll_lock;
    wire resetn_pixel;
    wire resetn_5x;

    Gowin_PLLVR u_pll (
        .clkout(clk_5x),
        .lock(pll_lock),
        .clkin(clk)
    );
    Gowin_CLKDIV u_div (
        .clkout(clk_pixel),
        .hclkin(clk_5x),
        .resetn(pll_lock)
    );
    reset_sync u_reset_pixel (
        .clk(clk_pixel),
        .ext_resetn(resetn & pll_lock),
        .resetn(resetn_pixel)
    );
    reset_sync u_reset_5x (
        .clk(clk_5x),
        .ext_resetn(resetn & pll_lock),
        .resetn(resetn_5x)
    );

    wire [2:0] button_sync;
    ff_sync u_btn_1 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_1), .sync_out(button_sync[0])
    );
    ff_sync u_btn_2 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_2), .sync_out(button_sync[1])
    );
    ff_sync u_btn_3 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_3), .sync_out(button_sync[2])
    );
    wire [4:0] button_pressed;
    debounce5 u_debounce (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .pin_n({2'b11, button_sync}),
        .pressed(button_pressed)
    );

    wire move_left;
    wire move_right;
    wire jump;
    wire bank;
    wire menu;
    wire chord_active_unused;
    wire [5:0] chord_frames_unused;
    wire unused_frame_tick;
    bit_nut_three_button_adapter u_input (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .frame_tick(unused_frame_tick),
        .btn_1_pressed(button_pressed[0]),
        .btn_2_pressed(button_pressed[1]),
        .btn_3_pressed(button_pressed[2]),
        .left(move_left),
        .right(move_right),
        .jump(jump),
        .bank(bank),
        .menu(menu),
        .chord_active_out(chord_active_unused),
        .chord_frames_out(chord_frames_unused)
    );

    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    bit_nut_video_core u_game (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .btn_left(move_left),
        .btn_right(move_right),
        .btn_jump(jump),
        .btn_bank(bank),
        .btn_menu(menu),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick_out(unused_frame_tick),
        .debug_mode(),
        .debug_hp(),
        .debug_risk(),
        .debug_score(),
        .debug_seconds()
    );

    tmds_tx u_hdmi (
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .resetn_pixel(resetn_pixel),
        .resetn_5x(resetn_5x),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .rgb(rgb),
        .tmds_clk_n(tmds_clk_n),
        .tmds_clk_p(tmds_clk_p),
        .tmds_d_n(tmds_d_n),
        .tmds_d_p(tmds_d_p)
    );
endmodule
