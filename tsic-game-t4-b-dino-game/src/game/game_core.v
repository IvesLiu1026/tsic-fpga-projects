`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module game_core #(
	parameter SVO_MODE             =   "640x480V",
	parameter SVO_FRAMERATE        =   60,
	parameter SVO_BITS_PER_PIXEL   =   24,
	parameter SVO_BITS_PER_RED     =    8,
	parameter SVO_BITS_PER_GREEN   =    8,
	parameter SVO_BITS_PER_BLUE    =    8,
	parameter SVO_BITS_PER_ALPHA   =    0
) (
	input clk,
	input resetn,
	input btn_left,
	input btn_right,
	input btn_start,
	input btn_skill,
	output out_axis_tvalid,
	input out_axis_tready,
	output [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output [0:0] out_axis_tuser
);
// The slowest and fastest difficulty tiers both need at most four concurrent
// falling objects.  Five slots retain one full slot of headroom while avoiding
// three unnecessary parallel collision/renderer lanes on the small GW1NSR-4C.
localparam MAX_OBJ = 5;
localparam LANE_BITS = 3;
localparam OBJ_Y_BITS = 10;

wire bg_tvalid;
wire bg_tready;
wire [SVO_BITS_PER_PIXEL-1:0] bg_tdata;
wire [0:0] bg_tuser;
wire sprite_tvalid;
wire sprite_tready;
wire [SVO_BITS_PER_PIXEL-1:0] sprite_tdata;
wire [0:0] sprite_tuser;

wire frame_tick = bg_tvalid && bg_tready && bg_tuser[0];
wire [2:0] game_state;
wire menu_cursor;
wire [1:0] selected_skin;
wire play_request;
wire skin_request;
wire skin_done;
wire skin_cancel;
wire [4:0] transition_timer;
wire [9:0] player_x;
wire player_dir;
wire [MAX_OBJ-1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus;
wire [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus;
wire [MAX_OBJ*3-1:0] obj_type_bus;
wire [7:0] timer;
wire [9:0] score;
wire [11:0] timer_bcd;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [3:0] shield_seconds;
wire [5:0] feedback_timer;
wire [2:0] feedback_kind;
wire feedback_negative;
wire [3:0] feedback_value;
wire [7:0] animation_phase;

dino_menu u_dino_menu (
	.clk(clk),
	.resetn(resetn),
	.game_state(game_state),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_enter(btn_start),
	.btn_back(btn_skill),
	.menu_cursor(menu_cursor),
	.selected_skin(selected_skin),
	.play_request(play_request),
	.skin_request(skin_request),
	.skin_done(skin_done),
	.skin_cancel(skin_cancel)
);

dino_game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.TIMER_START(60),
	.FPS(SVO_FRAMERATE)
) u_dino_game_ctrl (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_start(btn_start),
	.btn_skill(btn_skill),
	.play_request(play_request),
	.skin_request(skin_request),
	.skin_done(skin_done),
	.skin_cancel(skin_cancel),
	.game_state(game_state),
	.transition_timer(transition_timer),
	.player_x(player_x),
	.player_dir(player_dir),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.timer(timer),
	.score(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.shield_seconds(shield_seconds),
	.feedback_timer(feedback_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_value(feedback_value),
	.animation_phase(animation_phase)
);

dino_bg_layer #(
	`SVO_PASS_PARAMS
) u_dino_bg_layer (
	.clk(clk),
	.resetn(resetn),
	.game_state(game_state),
	.animation_phase(animation_phase),
	.out_axis_tvalid(bg_tvalid),
	.out_axis_tready(bg_tready),
	.out_axis_tdata(bg_tdata),
	.out_axis_tuser(bg_tuser)
);

dino_sprite_layer #(
	`SVO_PASS_PARAMS,
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS)
) u_dino_sprite_layer (
	.clk(clk),
	.resetn(resetn),
	.game_state(game_state),
	.animation_phase(animation_phase),
	.selected_skin(selected_skin),
	.player_x(player_x),
	.player_dir(player_dir),
	.shield_seconds(shield_seconds),
	.feedback_timer(feedback_timer),
	.feedback_negative(feedback_negative),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.in_axis_tvalid(bg_tvalid),
	.in_axis_tready(bg_tready),
	.in_axis_tdata(bg_tdata),
	.in_axis_tuser(bg_tuser),
	.out_axis_tvalid(sprite_tvalid),
	.out_axis_tready(sprite_tready),
	.out_axis_tdata(sprite_tdata),
	.out_axis_tuser(sprite_tuser)
);

dino_ui_layer #(
	`SVO_PASS_PARAMS
) u_dino_ui_layer (
	.clk(clk),
	.resetn(resetn),
	.game_state(game_state),
	.menu_cursor(menu_cursor),
	.selected_skin(selected_skin),
	.transition_timer(transition_timer),
	.animation_phase(animation_phase),
	.player_x(player_x),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.shield_seconds(shield_seconds),
	.feedback_timer(feedback_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_value(feedback_value),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.in_axis_tvalid(sprite_tvalid),
	.in_axis_tready(sprite_tready),
	.in_axis_tdata(sprite_tdata),
	.in_axis_tuser(sprite_tuser),
	.out_axis_tvalid(out_axis_tvalid),
	.out_axis_tready(out_axis_tready),
	.out_axis_tdata(out_axis_tdata),
	.out_axis_tuser(out_axis_tuser)
);
endmodule
