`timescale 1ns / 1ps

// Pixel-domain virtual Tang Nano 4K wrapper for DINO GAME.
//
// SDL exposes pressed-high controls.  They are converted to the board's
// active-low pins before passing through the production reset synchronizer,
// 2-FF synchronizers and 200,000-cycle debouncers.  The wrapper then runs the
// production game_core and production SVO raster encoder.
//
// Gowin PLL/CLKDIV analog behavior, OSER10, ELVDS, differential TMDS and the
// physical HDMI cable are intentionally outside this functional simulation.
module dino_full_spec_sim_top (
	input wire clk,
	input wire ext_resetn,
	input wire btn_left_pressed,
	input wire btn_right_pressed,
	input wire btn_start_pressed,
	input wire btn_skill_pressed,

	output wire [23:0] rgb,
	output wire video_valid,
	output wire pixel_valid,
	output wire frame_start,
	output wire hsync,
	output wire vsync,

	output wire debug_resetn_pixel,
	output wire [3:0] debug_pressed,
	output wire debug_frame_tick,
	output wire [2:0] debug_game_state,
	output wire debug_menu_cursor,
	output wire [1:0] debug_selected_skin,
	output wire [7:0] debug_timer,
	output wire [9:0] debug_score,
	output wire [9:0] debug_player_x,
	output wire [4:0] debug_obj_valid
);

wire resetn_pixel;
reset_sync u_reset_sync (
	.clk(clk),
	.ext_reset(ext_resetn),
	.resetn(resetn_pixel)
);
assign debug_resetn_pixel = resetn_pixel;

// Physical pins idle high and go low while pressed.
wire raw_left_n = ~btn_left_pressed;
wire raw_right_n = ~btn_right_pressed;
wire raw_start_n = ~btn_start_pressed;
wire raw_skill_n = ~btn_skill_pressed;
wire left_sync_n;
wire right_sync_n;
wire start_sync_n;
wire skill_sync_n;
wire left_pressed;
wire right_pressed;
wire start_pressed;
wire skill_pressed;

ff_sync u_left_sync (
	.clk(clk), .resetn(resetn_pixel), .in(raw_left_n), .out(left_sync_n)
);
ff_sync u_right_sync (
	.clk(clk), .resetn(resetn_pixel), .in(raw_right_n), .out(right_sync_n)
);
ff_sync u_start_sync (
	.clk(clk), .resetn(resetn_pixel), .in(raw_start_n), .out(start_sync_n)
);
ff_sync u_skill_sync (
	.clk(clk), .resetn(resetn_pixel), .in(raw_skill_n), .out(skill_sync_n)
);

debounce u_left_debounce (
	.clk(clk), .resetn(resetn_pixel), .in(left_sync_n), .out(left_pressed)
);
debounce u_right_debounce (
	.clk(clk), .resetn(resetn_pixel), .in(right_sync_n), .out(right_pressed)
);
debounce u_start_debounce (
	.clk(clk), .resetn(resetn_pixel), .in(start_sync_n), .out(start_pressed)
);
debounce u_skill_debounce (
	.clk(clk), .resetn(resetn_pixel), .in(skill_sync_n), .out(skill_pressed)
);

assign debug_pressed = {
	skill_pressed, start_pressed, right_pressed, left_pressed
};

wire game_tvalid;
wire game_tready;
wire [23:0] game_tdata;
wire [0:0] game_tuser;

game_core #(
	.SVO_MODE("640x480V"),
	.SVO_FRAMERATE(60)
) u_game (
	.clk(clk),
	.resetn(resetn_pixel),
	.btn_left(left_pressed),
	.btn_right(right_pressed),
	.btn_start(start_pressed),
	.btn_skill(skill_pressed),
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

// Simulation-only observation of existing production signals.
assign debug_frame_tick = u_game.frame_tick;
assign debug_game_state = u_game.game_state;
assign debug_menu_cursor = u_game.menu_cursor;
assign debug_selected_skin = u_game.selected_skin;
assign debug_timer = u_game.timer;
assign debug_score = u_game.score;
assign debug_player_x = u_game.player_x;
assign debug_obj_valid = u_game.obj_valid_bus;

endmodule
