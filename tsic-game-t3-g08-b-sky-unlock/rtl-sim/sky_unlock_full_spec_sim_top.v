`timescale 1ns / 1ps

// Pixel-domain virtual-board wrapper for SKY UNLOCK.
//
// The three simulation inputs are pressed-high for SDL convenience.  They are
// inverted here to reproduce the board's active-low pins, then pass through
// the same reset synchronizer, 2-FF synchronizer, 200,000-cycle debounce,
// three-button mapper, game core, renderer and SVO video encoder used by the
// production design below the Gowin PLL.
//
// This model intentionally stops at the encoded pixel-domain RGB/blank/HS/VS
// boundary.  PLL analog behavior, the 126 MHz OSER10 serializer, differential
// TMDS electrical behavior, cable/display lock and USB-JTAG are not simulated.
module sky_unlock_full_spec_sim_top (
	input wire clk,
	input wire resetn,
	input wire btn_left,
	input wire btn_right,
	input wire btn_action,

	output wire [23:0] rgb,
	output wire video_valid,
	output wire pixel_valid,
	output wire frame_start,
	output wire hsync,
	output wire vsync,

	output wire debug_resetn_pixel,
	output wire [2:0] debug_pressed,
	output wire debug_frame_tick,
	output wire [1:0] debug_hp,
	output wire debug_unlocked,
	output wire debug_game_over,
	output wire [9:0] debug_score,
	output wire [9:0] debug_player_x,
	output wire [9:0] debug_player_y,
	output wire debug_pickup_valid,
	output wire [9:0] debug_pickup_x,
	output wire [9:0] debug_pickup_y,
	output wire [5:0] debug_enemy_valid,
	output wire [3:0] debug_pshot_valid
);

wire resetn_pixel;
reset_sync u_reset_sync (
	.clk(clk),
	.ext_reset(resetn),
	.resetn(resetn_pixel)
);
assign debug_resetn_pixel = resetn_pixel;

// SDL buttons are pressed-high.  The physical pins are active-low.
wire raw_left_n = ~btn_left;
wire raw_right_n = ~btn_right;
wire raw_action_n = ~btn_action;
wire left_pressed;
wire right_pressed;
wire action_pressed;

button_conditioner #(
	.DEBOUNCE_CYCLES(200000)
) u_btn_left (
	.clk(clk),
	.resetn(resetn_pixel),
	.raw_n(raw_left_n),
	.pressed(left_pressed)
);

button_conditioner #(
	.DEBOUNCE_CYCLES(200000)
) u_btn_right (
	.clk(clk),
	.resetn(resetn_pixel),
	.raw_n(raw_right_n),
	.pressed(right_pressed)
);

button_conditioner #(
	.DEBOUNCE_CYCLES(200000)
) u_btn_action (
	.clk(clk),
	.resetn(resetn_pixel),
	.raw_n(raw_action_n),
	.pressed(action_pressed)
);

assign debug_pressed = {action_pressed, right_pressed, left_pressed};

wire move_left;
wire move_right;
wire move_up;
wire move_down;
wire fire;
wire frame_tick;

air_input_mapper u_input_mapper (
	.clk(clk),
	.resetn(resetn_pixel),
	.frame_tick(frame_tick),
	.btn_left_pressed(left_pressed),
	.btn_right_pressed(right_pressed),
	.btn_action_pressed(action_pressed),
	.move_left(move_left),
	.move_right(move_right),
	.move_up(move_up),
	.move_down(move_down),
	.fire(fire)
);

wire game_tvalid;
wire game_tready;
wire [23:0] game_tdata;
wire [0:0] game_tuser;

game_core #(
	.SVO_MODE("640x480V")
) u_game (
	.clk(clk),
	.resetn(resetn_pixel),
	.btn_left(move_left),
	.btn_right(move_right),
	.btn_up(move_up),
	.btn_down(move_down),
	.btn_fire(fire),
	.btn_start(fire),
	.frame_tick_out(frame_tick),
	.out_axis_tvalid(game_tvalid),
	.out_axis_tready(game_tready),
	.out_axis_tdata(game_tdata),
	.out_axis_tuser(game_tuser)
);

wire enc_tvalid;
wire [23:0] enc_tdata;
wire [3:0] enc_tuser;

svo_enc #(
	.SVO_MODE("640x480V")
) u_svo_enc (
	.clk(clk),
	.resetn(resetn_pixel),
	.in_axis_tvalid(game_tvalid),
	.in_axis_tready(game_tready),
	.in_axis_tdata(game_tdata),
	.in_axis_tuser(game_tuser),
	.out_axis_tvalid(enc_tvalid),
	.out_axis_tready(1'b1),
	.out_axis_tdata(enc_tdata),
	.out_axis_tuser(enc_tuser)
);

assign rgb = enc_tdata;
assign video_valid = enc_tvalid;
assign pixel_valid = enc_tvalid && !enc_tuser[3];
assign frame_start = enc_tvalid && enc_tuser[0];
assign hsync = enc_tvalid && enc_tuser[1];
assign vsync = enc_tvalid && enc_tuser[2];
assign debug_frame_tick = frame_tick;

// Simulation-only observability.  These taps do not change the production
// hierarchy or the synthesized board design.
assign debug_hp = u_game.player_hp;
assign debug_unlocked = u_game.shoot_unlocked;
assign debug_game_over = u_game.game_over;
assign debug_score = u_game.score;
assign debug_player_x = u_game.player_x;
assign debug_player_y = u_game.player_y;
assign debug_pickup_valid = u_game.pickup_valid;
assign debug_pickup_x = u_game.pickup_x;
assign debug_pickup_y = u_game.pickup_y;
assign debug_enemy_valid = u_game.enemy_valid_bus;
assign debug_pshot_valid = u_game.pshot_valid_bus;

endmodule
