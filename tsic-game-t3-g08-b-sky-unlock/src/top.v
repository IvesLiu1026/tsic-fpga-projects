`timescale 1ns / 1ps

module top (
	input wire clk,
	input wire resetn,
	input wire btn_left,
	input wire btn_right,
	input wire btn_action,

	output wire tmds_clk_n,
	output wire tmds_clk_p,
	output wire [2:0] tmds_d_n,
	output wire [2:0] tmds_d_p
);

wire clk_p;
wire clk_p5;
wire pll_lock;
wire sys_resetn;
wire btn_left_pressed;
wire btn_right_pressed;
wire btn_action_pressed;
wire move_left;
wire move_right;
wire move_up;
wire move_down;
wire fire_pressed;
wire frame_tick;
wire game_tvalid;
wire game_tready;
wire [23:0] game_tdata;
wire [0:0] game_tuser;

Gowin_CLKDIV u_clkdiv (
	.clkout(clk_p),
	.hclkin(clk_p5),
	.resetn(pll_lock)
);

Gowin_PLLVR u_pll (
	.clkout(clk_p5),
	.lock(pll_lock),
	.clkin(clk)
);

reset_sync u_reset_sync (
	.clk(clk_p),
	.ext_reset(resetn & pll_lock),
	.resetn(sys_resetn)
);

button_conditioner u_btn_left (
	.clk(clk_p), .resetn(sys_resetn),
	.raw_n(btn_left), .pressed(btn_left_pressed)
);
button_conditioner u_btn_right (
	.clk(clk_p), .resetn(sys_resetn),
	.raw_n(btn_right), .pressed(btn_right_pressed)
);
button_conditioner u_btn_action (
	.clk(clk_p), .resetn(sys_resetn),
	.raw_n(btn_action), .pressed(btn_action_pressed)
);

air_input_mapper u_input_mapper (
	.clk(clk_p),
	.resetn(sys_resetn),
	.frame_tick(frame_tick),
	.btn_left_pressed(btn_left_pressed),
	.btn_right_pressed(btn_right_pressed),
	.btn_action_pressed(btn_action_pressed),
	.move_left(move_left),
	.move_right(move_right),
	.move_up(move_up),
	.move_down(move_down),
	.fire(fire_pressed)
);

game_core #(
	.SVO_MODE("640x480V")
) u_game_core (
	.clk(clk_p),
	.resetn(sys_resetn),
	.btn_left(move_left),
	.btn_right(move_right),
	.btn_up(move_up),
	.btn_down(move_down),
	.btn_fire(fire_pressed),
	// ACTION solo fires during PLAY and restarts only after GAME OVER.
	.btn_start(fire_pressed),
	.frame_tick_out(frame_tick),
	.out_axis_tvalid(game_tvalid),
	.out_axis_tready(game_tready),
	.out_axis_tdata(game_tdata),
	.out_axis_tuser(game_tuser)
);

svo_hdmi #(
	.SVO_MODE("640x480V")
) u_svo_hdmi (
	.resetn(sys_resetn),
	.clk_pixel(clk_p),
	.clk_5x_pixel(clk_p5),
	.locked(pll_lock),
	.in_axis_tvalid(game_tvalid),
	.in_axis_tready(game_tready),
	.in_axis_tdata(game_tdata),
	.in_axis_tuser(game_tuser),
	.tmds_clk_n(tmds_clk_n),
	.tmds_clk_p(tmds_clk_p),
	.tmds_d_n(tmds_d_n),
	.tmds_d_p(tmds_d_p)
);

endmodule
