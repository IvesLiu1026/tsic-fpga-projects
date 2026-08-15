`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/dino_defs.vh"

// Procedural prehistoric dusk scene.  Keeping the full-screen background out
// of ROM recovers the BSRAM needed by the selectable 4bpp dinosaur atlas.
module dino_bg_layer #(
	`SVO_DEFAULT_PARAMS
) (
	input clk,
	input resetn,
	input [2:0] game_state,
	input [7:0] animation_phase,

	output reg out_axis_tvalid,
	input out_axis_tready,
	output reg [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output reg [0:0] out_axis_tuser
);
`SVO_DECLS

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;

function [9:0] abs_delta;
	input [9:0] a;
	input [9:0] b;
	begin
		abs_delta = a >= b ? a - b : b - a;
	end
endfunction

function [23:0] scene_pixel;
	input [9:0] x;
	input [9:0] y;
	input [7:0] phase;
	input [2:0] state;
	reg [9:0] sun_dx;
	reg [9:0] sun_dy;
	reg [9:0] ridge_a;
	reg [9:0] ridge_b;
	reg [9:0] ground_x;
	reg stripe;
	begin
		sun_dx = abs_delta(x, 10'd510);
		sun_dy = abs_delta(y, 10'd92);
		ridge_a = 10'd188 + {6'd0, (x[8:5] ^ x[6:3])};
		ridge_b = 10'd250 + {5'd0, (x[7:3] ^ {1'b0, x[8:5]})};
		ground_x = x + {3'd0, phase[4:0], 2'b00};
		stripe = ground_x[5:4] == 2'b00;

		// Values are BGR888, matching the official AXIS stream convention.
		if (y >= 10'd416)
			scene_pixel = 24'h130E0A;
		else if (y >= 10'd378)
			scene_pixel = stripe ? 24'h16402B : 24'h123723;
		else if (y >= 10'd350)
			scene_pixel = 24'h174B32;
		else if (y > ridge_b)
			scene_pixel = 24'h19291D;
		else if (y > ridge_a)
			scene_pixel = 24'h2B2730;
		else if (sun_dx + sun_dy < 10'd52)
			scene_pixel = 24'h43C7FF;
		else if (y < 10'd92)
			scene_pixel = 24'h2E160B;
		else if (y < 10'd180)
			scene_pixel = 24'h432514;
		else
			scene_pixel = 24'h573A25;

		// Sparse silhouettes: tall cycads and foreground stones.
		if ((x >= 10'd70 && x < 10'd82 && y >= 10'd258 && y < 10'd356) ||
			(x >= 10'd558 && x < 10'd570 && y >= 10'd274 && y < 10'd356))
			scene_pixel = 24'h101B12;
		if (((x >= 10'd38 && x < 10'd114) || (x >= 10'd526 && x < 10'd606)) &&
			y >= 10'd238 && y < 10'd286 && ((x[5:3] ^ y[5:3]) < 3'd3))
			scene_pixel = 24'h11251A;
		if (y >= 10'd366 && ((x >= 10'd6 && x < 10'd70) ||
			(x >= 10'd590 && x < 10'd638)))
			scene_pixel = 24'h151C17;

		// Title/skin views get a calm vignette at the top without a bitmap.
		if ((state == `DINO_STATE_TITLE || state == `DINO_STATE_SKIN) &&
			y < 10'd36 && (x < 10'd36 || x >= 10'd604))
			scene_pixel = 24'h160C08;
	end
endfunction

always @(posedge clk) begin
	if (!resetn) begin
		hcursor <= 0;
		vcursor <= 0;
		out_axis_tvalid <= 1'b0;
		out_axis_tdata <= 0;
		out_axis_tuser <= 0;
	end else if (!out_axis_tvalid || out_axis_tready) begin
		out_axis_tvalid <= 1'b1;
		out_axis_tdata <= scene_pixel(hcursor, vcursor, animation_phase, game_state);
		out_axis_tuser[0] <= hcursor == 0 && vcursor == 0;

		if (hcursor == SVO_HOR_PIXELS - 1) begin
			hcursor <= 0;
			if (vcursor == SVO_VER_PIXELS - 1)
				vcursor <= 0;
			else
				vcursor <= vcursor + 1'b1;
		end else begin
			hcursor <= hcursor + 1'b1;
		end
	end
end
endmodule
