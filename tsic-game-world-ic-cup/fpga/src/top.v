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
    world_ic_cup_top_core #(.THREE_BUTTON_MODE(1'b0)) u_core (
        .clk(clk), .resetn(resetn),
        .btn_1(btn_1), .btn_2(btn_2), .btn_3(btn_3),
        .btn_4(btn_4), .btn_5(btn_5),
        .tmds_clk_n(tmds_clk_n), .tmds_clk_p(tmds_clk_p),
        .tmds_d_n(tmds_d_n), .tmds_d_p(tmds_d_p)
    );
endmodule

module top_3btn (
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
    world_ic_cup_top_core #(.THREE_BUTTON_MODE(1'b1)) u_core (
        .clk(clk), .resetn(resetn),
        .btn_1(btn_1), .btn_2(btn_2), .btn_3(btn_3),
        .btn_4(btn_4), .btn_5(btn_5),
        .tmds_clk_n(tmds_clk_n), .tmds_clk_p(tmds_clk_p),
        .tmds_d_n(tmds_d_n), .tmds_d_p(tmds_d_p)
    );
endmodule

module world_ic_cup_top_core #(
    parameter THREE_BUTTON_MODE = 1'b0
) (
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

    wire btn_1_sync;
    wire btn_2_sync;
    wire btn_3_sync;
    wire btn_4_sync;
    wire btn_5_sync;
    ff_sync u_btn_1 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_1), .sync_out(btn_1_sync)
    );
    ff_sync u_btn_2 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_2), .sync_out(btn_2_sync)
    );
    ff_sync u_btn_3 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_3), .sync_out(btn_3_sync)
    );
    ff_sync u_btn_4 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_4), .sync_out(btn_4_sync)
    );
    ff_sync u_btn_5 (
        .clk(clk_pixel), .resetn(resetn_pixel),
        .async_in(btn_5), .sync_out(btn_5_sync)
    );

    wire [4:0] btn_pressed;
    debounce5 u_buttons (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .pin_n({
            btn_5_sync, btn_4_sync, btn_3_sync,
            btn_2_sync, btn_1_sync
        }),
        .pressed(btn_pressed)
    );

    wire move_left;
    wire move_right;
    wire action;
    wire kick;
    wire menu;
    wire game_frame_tick;
    coinfall_input_mapper #(
        .THREE_BUTTON_MODE(THREE_BUTTON_MODE)
    ) u_input (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .frame_tick(game_frame_tick),
        .btn_1_pressed(btn_pressed[0]),
        .btn_2_pressed(btn_pressed[1]),
        .btn_3_pressed(btn_pressed[2]),
        .btn_4_pressed(btn_pressed[3]),
        .btn_5_pressed(btn_pressed[4]),
        .left(move_left),
        .right(move_right),
        .action(action),
        .kick(kick),
        .menu(menu)
    );

    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    coinfall_video_core u_game (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .btn_left(move_left),
        .btn_right(move_right),
        .btn_action(action),
        .btn_kick(kick),
        .btn_menu(menu),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick_out(game_frame_tick)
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
