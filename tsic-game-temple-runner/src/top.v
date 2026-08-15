`timescale 1ns/1ps

module top (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_1,
    input  wire       btn_2,
    input  wire       btn_3,
    input  wire       btn_4,
    input  wire       btn_5,
    output wire       tmds_clk_n,
    output wire       tmds_clk_p,
    output wire [2:0] tmds_d_n,
    output wire [2:0] tmds_d_p
);
    wire clk_pixel, clk_5x, pll_lock;
    wire resetn_pixel, resetn_5x;

    Gowin_PLLVR u_pll(.clkout(clk_5x),.lock(pll_lock),.clkin(clk));
    Gowin_CLKDIV u_div(.clkout(clk_pixel),.hclkin(clk_5x),.resetn(pll_lock));
    reset_sync u_reset_pixel(.clk(clk_pixel),.ext_resetn(resetn & pll_lock),.resetn(resetn_pixel));
    reset_sync u_reset_5x(.clk(clk_5x),.ext_resetn(resetn & pll_lock),.resetn(resetn_5x));

    // Canonical TSIC-HW-TN4K-5BTN physical layer. All pins are raw,
    // asynchronous, active-low inputs; semantics are assigned only here.
    wire btn_1_sync, btn_2_sync, btn_3_sync, btn_4_sync, btn_5_sync;
    wire [4:0] btn_pressed;
    wire left_pressed, right_pressed, jump_pressed, slide_pressed, phase_pressed;
    ff_sync u_btn_1_sync(.clk(clk_pixel),.resetn(resetn_pixel),.async_in(btn_1),.sync_out(btn_1_sync));
    ff_sync u_btn_2_sync(.clk(clk_pixel),.resetn(resetn_pixel),.async_in(btn_2),.sync_out(btn_2_sync));
    ff_sync u_btn_3_sync(.clk(clk_pixel),.resetn(resetn_pixel),.async_in(btn_3),.sync_out(btn_3_sync));
    ff_sync u_btn_4_sync(.clk(clk_pixel),.resetn(resetn_pixel),.async_in(btn_4),.sync_out(btn_4_sync));
    ff_sync u_btn_5_sync(.clk(clk_pixel),.resetn(resetn_pixel),.async_in(btn_5),.sync_out(btn_5_sync));
    debounce5 u_buttons (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .pin_n({btn_5_sync,btn_4_sync,btn_3_sync,btn_2_sync,btn_1_sync}),
        .pressed(btn_pressed)
    );
    runner_input_mapper u_input_mapper (
        .btn_1_pressed(btn_pressed[0]), .btn_2_pressed(btn_pressed[1]),
        .btn_3_pressed(btn_pressed[2]), .btn_4_pressed(btn_pressed[3]),
        .btn_5_pressed(btn_pressed[4]), .left(left_pressed), .right(right_pressed),
        .jump(jump_pressed), .slide(slide_pressed), .phase(phase_pressed)
    );

    wire [23:0] rgb;
    wire de, hsync_n, vsync_n;
    runner_video_core u_game (
        .clk(clk_pixel),.resetn(resetn_pixel),.btn_left(left_pressed),.btn_right(right_pressed),
        .btn_jump(jump_pressed),.btn_slide(slide_pressed),.btn_phase(phase_pressed),.rgb(rgb),.de(de),
        .hsync_n(hsync_n),.vsync_n(vsync_n)
    );
    tmds_tx u_hdmi (
        .clk_pixel(clk_pixel),.clk_5x(clk_5x),.resetn_pixel(resetn_pixel),.resetn_5x(resetn_5x),
        .de(de),.hsync_n(hsync_n),.vsync_n(vsync_n),.rgb(rgb),
        .tmds_clk_n(tmds_clk_n),.tmds_clk_p(tmds_clk_p),.tmds_d_n(tmds_d_n),.tmds_d_p(tmds_d_p)
    );
endmodule
