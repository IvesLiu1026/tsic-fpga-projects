`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module game_core #(
	parameter SVO_MODE = "640x480V",
	parameter SVO_FRAMERATE = 60,
	parameter SVO_BITS_PER_PIXEL = 24,
	parameter SVO_BITS_PER_RED = 8,
	parameter SVO_BITS_PER_GREEN = 8,
	parameter SVO_BITS_PER_BLUE = 8,
	parameter SVO_BITS_PER_ALPHA = 0
) (
	input wire clk,
	input wire resetn,
	input wire btn_left,
	input wire btn_right,
	input wire btn_up,
	input wire btn_down,
	input wire btn_fire,
	input wire btn_start,

	output wire frame_tick_out,
	output wire out_axis_tvalid,
	input wire out_axis_tready,
	output wire [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output wire [0:0] out_axis_tuser
);

localparam MAX_ENEMY = 6;
localparam MAX_PSHOT = 4;
localparam MAX_ESHOT = 4;

wire bg_tvalid;
wire bg_tready;
wire [SVO_BITS_PER_PIXEL-1:0] bg_tdata;
wire [0:0] bg_tuser;

wire obj_tvalid;
wire obj_tready;
wire [SVO_BITS_PER_PIXEL-1:0] obj_tdata;
wire [0:0] obj_tuser;

wire ui_tvalid;
wire ui_tready;
wire [SVO_BITS_PER_PIXEL-1:0] ui_tdata;
wire [0:0] ui_tuser;

wire frame_tick = bg_tvalid && bg_tready && bg_tuser[0];
assign frame_tick_out = frame_tick;
wire [9:0] player_x;
wire [9:0] player_y;
wire [1:0] player_hp;
wire shoot_unlocked;
wire player_flash;
wire [MAX_ENEMY-1:0] enemy_valid_bus;
wire [MAX_ENEMY*10-1:0] enemy_x_bus;
wire [MAX_ENEMY*10-1:0] enemy_y_bus;
wire [MAX_PSHOT-1:0] pshot_valid_bus;
wire [MAX_PSHOT*10-1:0] pshot_x_bus;
wire [MAX_PSHOT*10-1:0] pshot_y_bus;
wire [MAX_ESHOT-1:0] eshot_valid_bus;
wire [MAX_ESHOT*10-1:0] eshot_x_bus;
wire [MAX_ESHOT*10-1:0] eshot_y_bus;
wire pickup_valid;
wire [9:0] pickup_x;
wire [9:0] pickup_y;
wire [9:0] score;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [11:0] survival_bcd;
wire game_over;

air_game_ctrl #(
	.MAX_ENEMY(MAX_ENEMY),
	.MAX_PSHOT(MAX_PSHOT),
	.MAX_ESHOT(MAX_ESHOT)
) u_air_game_ctrl (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_up(btn_up),
	.btn_down(btn_down),
	.btn_fire(btn_fire),
	.btn_start(btn_start),
	.player_x(player_x),
	.player_y(player_y),
	.player_hp(player_hp),
	.shoot_unlocked(shoot_unlocked),
	.player_flash(player_flash),
	.enemy_valid_bus(enemy_valid_bus),
	.enemy_x_bus(enemy_x_bus),
	.enemy_y_bus(enemy_y_bus),
	.pshot_valid_bus(pshot_valid_bus),
	.pshot_x_bus(pshot_x_bus),
	.pshot_y_bus(pshot_y_bus),
	.eshot_valid_bus(eshot_valid_bus),
	.eshot_x_bus(eshot_x_bus),
	.eshot_y_bus(eshot_y_bus),
	.pickup_valid(pickup_valid),
	.pickup_x(pickup_x),
	.pickup_y(pickup_y),
	.score(score),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.survival_bcd(survival_bcd),
	.game_over(game_over)
);

air_bg_layer #(
	`SVO_PASS_PARAMS
) u_air_bg_layer (
	.clk(clk),
	.resetn(resetn),
	.out_axis_tvalid(bg_tvalid),
	.out_axis_tready(bg_tready),
	.out_axis_tdata(bg_tdata),
	.out_axis_tuser(bg_tuser)
);

air_obj_layer #(
	`SVO_PASS_PARAMS,
	.MAX_ENEMY(MAX_ENEMY),
	.MAX_PSHOT(MAX_PSHOT),
	.MAX_ESHOT(MAX_ESHOT)
) u_air_obj_layer (
	.clk(clk),
	.resetn(resetn),
	.player_x(player_x),
	.player_y(player_y),
	.player_flash(player_flash),
	.shoot_unlocked(shoot_unlocked),
	.enemy_valid_bus(enemy_valid_bus),
	.enemy_x_bus(enemy_x_bus),
	.enemy_y_bus(enemy_y_bus),
	.pshot_valid_bus(pshot_valid_bus),
	.pshot_x_bus(pshot_x_bus),
	.pshot_y_bus(pshot_y_bus),
	.eshot_valid_bus(eshot_valid_bus),
	.eshot_x_bus(eshot_x_bus),
	.eshot_y_bus(eshot_y_bus),
	.pickup_valid(pickup_valid),
	.pickup_x(pickup_x),
	.pickup_y(pickup_y),
	.in_axis_tvalid(bg_tvalid),
	.in_axis_tready(bg_tready),
	.in_axis_tdata(bg_tdata),
	.in_axis_tuser(bg_tuser),
	.out_axis_tvalid(obj_tvalid),
	.out_axis_tready(obj_tready),
	.out_axis_tdata(obj_tdata),
	.out_axis_tuser(obj_tuser)
);

air_ui_layer #(
	`SVO_PASS_PARAMS
) u_air_ui_layer (
	.clk(clk),
	.resetn(resetn),
	.survival_bcd(survival_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.player_hp(player_hp),
	.shoot_unlocked(shoot_unlocked),
	.game_over(game_over),
	.in_axis_tvalid(obj_tvalid),
	.in_axis_tready(obj_tready),
	.in_axis_tdata(obj_tdata),
	.in_axis_tuser(obj_tuser),
	.out_axis_tvalid(ui_tvalid),
	.out_axis_tready(ui_tready),
	.out_axis_tdata(ui_tdata),
	.out_axis_tuser(ui_tuser)
);

air_result_overlay #(
	`SVO_PASS_PARAMS
) u_air_result_overlay (
	.clk(clk),
	.resetn(resetn),
	.show(game_over),
	.in_axis_tvalid(ui_tvalid),
	.in_axis_tready(ui_tready),
	.in_axis_tdata(ui_tdata),
	.in_axis_tuser(ui_tuser),
	.out_axis_tvalid(out_axis_tvalid),
	.out_axis_tready(out_axis_tready),
	.out_axis_tdata(out_axis_tdata),
	.out_axis_tuser(out_axis_tuser)
);

endmodule
