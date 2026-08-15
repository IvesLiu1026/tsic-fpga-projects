`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/game_defs.vh"

module air_bg_layer #(
	`SVO_DEFAULT_PARAMS
) (
	input wire clk,
	input wire resetn,
	output reg out_axis_tvalid,
	input wire out_axis_tready,
	output reg [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output reg [0:0] out_axis_tuser
);
`SVO_DECLS

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
reg [7:0] frame_phase;

wire in_playfield = vcursor >= `PLAY_Y0 && vcursor < `PLAY_Y1;
wire [9:0] drift_y = vcursor[9:0] + {2'b00, frame_phase};
wire star_a =
	in_playfield &&
	hcursor[5:0] == {frame_phase[2:0], 3'b101} &&
	drift_y[5:0] == 6'h12;
wire star_b =
	in_playfield &&
	hcursor[6:0] == {frame_phase[3:0], 3'b011} &&
	drift_y[6:0] == 7'h4a;
wire star_c =
	in_playfield &&
	(hcursor[7:0] ^ drift_y[7:0]) == 8'ha7 &&
	hcursor[2:0] == 3'b010;
wire lane_glow =
	in_playfield &&
	(hcursor == 10'd159 || hcursor == 10'd319 ||
	 hcursor == 10'd479) &&
	vcursor[4];
wire horizon_glow =
	in_playfield && vcursor >= 10'd390 &&
	((hcursor[5:0] + frame_phase[5:0]) < 6'd2);

wire [23:0] bg_pixel =
	!in_playfield ? 24'h090706 :
	star_a ? 24'hfff4c8 :
	star_b ? 24'hc8b870 :
	star_c ? 24'h8c7448 :
	horizon_glow ? 24'h382818 :
	lane_glow ? 24'h211912 :
	24'h170f09;

always @(posedge clk) begin
	if (!resetn) begin
		hcursor <= 0;
		vcursor <= 0;
		frame_phase <= 0;
		out_axis_tvalid <= 0;
		out_axis_tdata <= 0;
		out_axis_tuser <= 0;
	end else if (!out_axis_tvalid || out_axis_tready) begin
		out_axis_tvalid <= 1;
		out_axis_tdata <= bg_pixel;
		out_axis_tuser[0] <= hcursor == 0 && vcursor == 0;

		if (hcursor == 0 && vcursor == 0)
			frame_phase <= frame_phase + 1'b1;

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
