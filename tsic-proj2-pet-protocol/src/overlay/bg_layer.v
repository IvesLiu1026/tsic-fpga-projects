`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module bg_layer #(
	`SVO_DEFAULT_PARAMS,
	parameter BG_SRC_X_BITS = 5,
	parameter BG_SRC_Y_BITS = 5,
	parameter BG_TILE_FILE = ""
) (
	input clk,
	input resetn,

	output reg out_axis_tvalid,
	input out_axis_tready,
	output reg [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output reg [0:0] out_axis_tuser
);
`SVO_DECLS

// Ten-color BGR888 cabinet palette. The whole scene is generated from pixel
// coordinates, so the arcade background consumes no sprite RAM.
localparam [23:0] SKY        = 24'h21181A;
localparam [23:0] SKY_SCAN   = 24'h1C1417;
localparam [23:0] GOLD       = 24'h4FA8D4;
localparam [23:0] CITY       = 24'h31242C;
localparam [23:0] CITY_ALT   = 24'h3B2B37;
localparam [23:0] WINDOW     = 24'h638FB0;
localparam [23:0] BRICK      = 24'h3C3C69;
localparam [23:0] BRICK_DARK = 24'h2B2B50;
localparam [23:0] CABINET    = 24'h151114;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
reg pipe_valid;
reg pipe_tuser;
reg [23:0] pipe_color;

wire city_high_profile = &hcursor[7:5] ||
	(hcursor[7] && !hcursor[6] && hcursor[5]);
wire city_mid_profile = hcursor[6] ^ hcursor[5];
wire in_city = vcursor < 352 && (
	vcursor >= 288 ||
	(vcursor >= 240 && city_mid_profile) ||
	(vcursor >= 192 && city_high_profile)
);
wire city_edge = in_city && hcursor[4:0] == 0;
wire city_window = in_city && !city_edge &&
	(hcursor[4:2] == 3'b010 || hcursor[4:2] == 3'b101) &&
	vcursor[4:2] == 3'b011 && (hcursor[8] ^ vcursor[5]);

wire star_a = !in_city && vcursor < 352 && hcursor[5:0] == 6'd13 &&
	vcursor[5:0] == 6'd17 && hcursor[8];

wire in_floor = vcursor >= 352 && vcursor < 416;
wire brick_row = vcursor[3];
wire brick_mortar_y = vcursor[2:0] == 0;
wire brick_mortar_x = brick_row ? hcursor[4:0] == 0 : hcursor[4:0] == 5'd16;
wire cabinet_edge = hcursor < 8 || hcursor >= 632 || vcursor == 415;

reg [23:0] scene_color;
always @(*) begin
	scene_color = vcursor[2:0] == 0 ? SKY_SCAN : SKY;

	if (star_a)
		scene_color = GOLD;

	if (in_city) begin
		scene_color = hcursor[5] ? CITY_ALT : CITY;
		if (city_edge)
			scene_color = CABINET;
		else if (city_window)
			scene_color = WINDOW;
	end

	if (in_floor) begin
		scene_color = brick_row ^ hcursor[5] ? BRICK : BRICK_DARK;
		if (brick_mortar_y || brick_mortar_x)
			scene_color = CABINET;
	end

	if (cabinet_edge)
		scene_color = CABINET;
end

always @(posedge clk) begin
	if (!resetn) begin
		hcursor <= 0;
		vcursor <= 0;
		pipe_valid <= 0;
		pipe_tuser <= 0;
		pipe_color <= SKY;
		out_axis_tvalid <= 0;
		out_axis_tdata <= 0;
		out_axis_tuser <= 0;
	end else if (!out_axis_tvalid || out_axis_tready) begin
		out_axis_tvalid <= pipe_valid;
		out_axis_tdata <= pipe_color;
		out_axis_tuser[0] <= pipe_tuser;

		pipe_valid <= 1;
		pipe_tuser <= hcursor == 0 && vcursor == 0;
		pipe_color <= scene_color;

		if (hcursor == SVO_HOR_PIXELS - 1) begin
			hcursor <= 0;
			if (vcursor == SVO_VER_PIXELS - 1) begin
				vcursor <= 0;
			end else begin
				vcursor <= vcursor + 1'b1;
			end
		end else begin
			hcursor <= hcursor + 1'b1;
		end
	end
end

endmodule
