`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module game_core #(
	parameter SVO_MODE             =   "640x480V",
	parameter SVO_FRAMERATE        =   60,
	parameter SVO_BITS_PER_PIXEL   =   24,
	parameter SVO_BITS_PER_RED     =    8,
	parameter SVO_BITS_PER_GREEN   =    8,
	parameter SVO_BITS_PER_BLUE    =    8,
	parameter SVO_BITS_PER_ALPHA   =    0,
	parameter SKILL_ENABLE         =    1,
	parameter SKILL_DURATION       =     3
) (
	input clk,
	input resetn,

	input btn_left,
	input btn_right,
	input btn_jump,
	input btn_fire,
	input btn_start,
	input btn_skill,

	output out_axis_tvalid,
	input out_axis_tready,
	output [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output [0:0] out_axis_tuser
);
localparam MAX_OBJ = 6;
localparam LANE_BITS = 4;
localparam XOFF_BITS = 4;
localparam OBJ_TYPE_BITS = 3;
localparam OBJ_Y_BITS = 10;

wire bg_tvalid;
wire bg_tready;
wire [SVO_BITS_PER_PIXEL-1:0] bg_tdata;
wire [0:0] bg_tuser;

wire obj_tvalid;
wire obj_tready;
wire [SVO_BITS_PER_PIXEL-1:0] obj_tdata;
wire [0:0] obj_tuser;

wire frame_tick;
wire [9:0] player_x;
wire [9:0] player_y;
wire player_dir;
wire player_moving;
wire bullet_active;
wire [9:0] bullet_x;
wire [9:0] bullet_y;
wire [MAX_OBJ              -1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS    -1:0] obj_lane_bus;
wire [MAX_OBJ*XOFF_BITS    -1:0] obj_xoff_bus;
wire [MAX_OBJ*OBJ_Y_BITS   -1:0] obj_ypos_bus;
wire [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus;
wire [7:0] timer;
wire [9:0] score;
wire [11:0] timer_bcd;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [11:0] rank2_bcd;
wire [11:0] rank3_bcd;
wire [2:0] skill_charge;
wire [7:0] skill_timer;
wire skill_on;
wire game_over;
wire [2:0] ui_state;
wire [2:0] sector;
wire [1:0] reward_cursor;
wire [2:0] combo_chain;
wire [1:0] code_step;
wire [1:0] style_event;
wire [4:0] style_timer;
wire [1:0] feedback_kind;
wire feedback_negative;
wire [7:0] feedback_bcd;

// Frame start signal
assign frame_tick = bg_tvalid && bg_tready && bg_tuser[0];

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SKILL_ENABLE(SKILL_ENABLE),
	.SKILL_DURATION(SKILL_DURATION)
) u_game_ctrl (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),

	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_jump(btn_jump),
	.btn_fire(btn_fire),
	.btn_start(btn_start),
	.btn_skill(btn_skill),

	.player_x(player_x),
	.player_y(player_y),
	.player_dir(player_dir),
	.player_moving(player_moving),
	.bullet_active(bullet_active),
	.bullet_x(bullet_x),
	.bullet_y(bullet_y),

	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_xoff_bus(obj_xoff_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),

	.timer(timer),
	.score(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.rank2_bcd(rank2_bcd),
	.rank3_bcd(rank3_bcd),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.game_over(game_over),
	.ui_state(ui_state),
	.sector(sector),
	.reward_cursor(reward_cursor),
	.combo_chain(combo_chain),
	.code_step(code_step),
	.style_event(style_event),
	.style_timer(style_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_bcd(feedback_bcd)
);

bg_layer #(
	`SVO_PASS_PARAMS,
	.BG_SRC_X_BITS(5),
	.BG_SRC_Y_BITS(5),
	.BG_TILE_FILE("src/assets/background.mem")
) u_bg_layer (
	.clk(clk),
	.resetn(resetn),

	.out_axis_tvalid(bg_tvalid),
	.out_axis_tready(bg_tready),
	.out_axis_tdata(bg_tdata),
	.out_axis_tuser(bg_tuser)
);

obj_layer #(
	`SVO_PASS_PARAMS,
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS)
) u_obj_layer (
	.clk(clk),
	.resetn(resetn),

	.player_x(player_x),
	.player_y(player_y),
	.player_dir(player_dir),
	.player_moving(player_moving),
	.skill_on(skill_on),
	.bullet_active(bullet_active),
	.bullet_x(bullet_x),
	.bullet_y(bullet_y),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_xoff_bus(obj_xoff_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),

	.in_axis_tvalid(bg_tvalid),
	.in_axis_tready(bg_tready),
	.in_axis_tdata(bg_tdata),
	.in_axis_tuser(bg_tuser),

	.out_axis_tvalid(obj_tvalid),
	.out_axis_tready(obj_tready),
	.out_axis_tdata(obj_tdata),
	.out_axis_tuser(obj_tuser)
);

theme_overlay #(
	`SVO_PASS_PARAMS
) u_theme_overlay (
	.clk(clk),
	.resetn(resetn),

	.ui_state(ui_state),
	.sector(sector),
	.reward_cursor(reward_cursor),
	.score_value(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.rank2_bcd(rank2_bcd),
	.rank3_bcd(rank3_bcd),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.combo_chain(combo_chain),
	.code_step(code_step),
	.style_event(style_event),
	.style_timer(style_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_bcd(feedback_bcd),

	.in_axis_tvalid(obj_tvalid),
	.in_axis_tready(obj_tready),
	.in_axis_tdata(obj_tdata),
	.in_axis_tuser(obj_tuser),

	.out_axis_tvalid(out_axis_tvalid),
	.out_axis_tready(out_axis_tready),
	.out_axis_tdata(out_axis_tdata),
	.out_axis_tuser(out_axis_tuser)
);
endmodule
