`timescale 1ns/1ps

module top (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_left,
    input  wire       btn_action,
    input  wire       btn_right,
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

    // Each domain asserts reset asynchronously and releases it through its own
    // synchronizer. The 126 MHz OSER10 reset never uses the pixel-domain reset.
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

    // Physical pins are asynchronous active-low inputs in LEFT/ACTION/RIGHT
    // order. Synchronize the raw levels before the shared debounce timebase.
    wire btn_left_sync_n;
    wire btn_action_sync_n;
    wire btn_right_sync_n;
    wire [2:0] btn_pressed;
    ff_sync u_btn_left_sync (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .async_in(btn_left),
        .sync_out(btn_left_sync_n)
    );
    ff_sync u_btn_action_sync (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .async_in(btn_action),
        .sync_out(btn_action_sync_n)
    );
    ff_sync u_btn_right_sync (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .async_in(btn_right),
        .sync_out(btn_right_sync_n)
    );
    debounce3 u_buttons (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .pin_n({btn_right_sync_n, btn_action_sync_n, btn_left_sync_n}),
        .pressed(btn_pressed)
    );

    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    last_signal_video_core u_game (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .btn_left(btn_pressed[0]),
        .btn_action(btn_pressed[1]),
        .btn_right(btn_pressed[2]),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n)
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
