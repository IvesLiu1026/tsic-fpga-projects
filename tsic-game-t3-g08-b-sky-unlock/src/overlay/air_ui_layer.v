`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/game_defs.vh"

module air_ui_layer #(
	`SVO_DEFAULT_PARAMS
) (
	input wire clk,
	input wire resetn,
	input wire [11:0] survival_bcd,
	input wire [11:0] score_bcd,
	input wire [11:0] high_score_bcd,
	input wire [1:0] player_hp,
	input wire shoot_unlocked,
	input wire game_over,

	input wire in_axis_tvalid,
	output wire in_axis_tready,
	input wire [SVO_BITS_PER_PIXEL-1:0] in_axis_tdata,
	input wire [0:0] in_axis_tuser,

	output wire out_axis_tvalid,
	input wire out_axis_tready,
	output wire [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output wire [0:0] out_axis_tuser
);
`SVO_DECLS

localparam [23:0] UI_BG = 24'h0b0807;
localparam [23:0] HP_COLOR = 24'h6658ff;
localparam [23:0] HP_EMPTY = 24'h211817;
localparam [23:0] LOCKED_COLOR = 24'h6658ff;
localparam [23:0] READY_COLOR = 24'ha8f05c;
localparam [23:0] TIME_COLOR = 24'hd8d0c0;
localparam [23:0] SCORE_COLOR = 24'hfff0a0;
localparam [23:0] BEST_COLOR = 24'h5ad8ff;
localparam [23:0] OVER_COLOR = 24'h6658ff;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
reg [5:0] blink_cnt;
reg blink_on;

wire fire = in_axis_tvalid && in_axis_tready;
wire [`SVO_XYBITS-1:0] pixel_x = hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = vcursor;
wire in_ui = pixel_y < `PLAY_Y0 || pixel_y >= `PLAY_Y1;

function seven_segment_on;
	input [3:0] digit;
	input [2:0] segment;
	begin
		case (digit)
			0: seven_segment_on = segment != 3'd6;
			1: seven_segment_on = segment == 3'd1 || segment == 3'd2;
			2: seven_segment_on =
				segment == 3'd0 || segment == 3'd1 ||
				segment == 3'd6 || segment == 3'd4 ||
				segment == 3'd3;
			3: seven_segment_on =
				segment == 3'd0 || segment == 3'd1 ||
				segment == 3'd6 || segment == 3'd2 ||
				segment == 3'd3;
			4: seven_segment_on =
				segment == 3'd5 || segment == 3'd6 ||
				segment == 3'd1 || segment == 3'd2;
			5: seven_segment_on =
				segment == 3'd0 || segment == 3'd5 ||
				segment == 3'd6 || segment == 3'd2 ||
				segment == 3'd3;
			6: seven_segment_on =
				segment == 3'd0 || segment == 3'd5 ||
				segment == 3'd6 || segment == 3'd4 ||
				segment == 3'd2 || segment == 3'd3;
			7: seven_segment_on =
				segment == 3'd0 || segment == 3'd1 ||
				segment == 3'd2;
			8: seven_segment_on = 1;
			9: seven_segment_on =
				segment == 3'd0 || segment == 3'd1 ||
				segment == 3'd2 || segment == 3'd3 ||
				segment == 3'd5 || segment == 3'd6;
			default: seven_segment_on = 0;
		endcase
	end
endfunction

function digit_pixel;
	input [9:0] px;
	input [9:0] py;
	input [9:0] base_x;
	input [9:0] base_y;
	input [3:0] digit;
	reg [9:0] lx;
	reg [9:0] ly;
	reg hit;
	begin
		lx = px - base_x;
		ly = py - base_y;
		hit = 0;
		if (lx < 18 && ly < 32) begin
			if (seven_segment_on(digit, 0) && ly < 3 && lx >= 3 && lx < 15)
				hit = 1;
			if (seven_segment_on(digit, 1) && lx >= 15 && ly >= 3 && ly < 15)
				hit = 1;
			if (seven_segment_on(digit, 2) && lx >= 15 && ly >= 17 && ly < 29)
				hit = 1;
			if (seven_segment_on(digit, 3) && ly >= 29 && lx >= 3 && lx < 15)
				hit = 1;
			if (seven_segment_on(digit, 4) && lx < 3 && ly >= 17 && ly < 29)
				hit = 1;
			if (seven_segment_on(digit, 5) && lx < 3 && ly >= 3 && ly < 15)
				hit = 1;
			if (seven_segment_on(digit, 6) && ly >= 14 && ly < 18 && lx >= 3 && lx < 15)
				hit = 1;
		end
		digit_pixel = hit;
	end
endfunction

function field_pixel;
	input [9:0] px;
	input [9:0] py;
	input [9:0] base_x;
	input [11:0] bcd;
	begin
		field_pixel =
			digit_pixel(px, py, base_x, 10'd432, bcd[11:8]) ||
			digit_pixel(px, py, base_x + 10'd23, 10'd432, bcd[7:4]) ||
			digit_pixel(px, py, base_x + 10'd46, 10'd432, bcd[3:0]);
	end
endfunction

wire hp1_box = pixel_x >= 16 && pixel_x < 40 && pixel_y >= 4 && pixel_y < 12;
wire hp2_box = pixel_x >= 46 && pixel_x < 70 && pixel_y >= 4 && pixel_y < 12;
wire hp3_box = pixel_x >= 76 && pixel_x < 100 && pixel_y >= 4 && pixel_y < 12;
wire hp_box = hp1_box || hp2_box || hp3_box;
wire hp_filled =
	(hp1_box && player_hp >= 1) ||
	(hp2_box && player_hp >= 2) ||
	(hp3_box && player_hp >= 3);

wire unlock_border =
	pixel_x >= 516 && pixel_x < 628 &&
	pixel_y >= 3 && pixel_y < 13;
wire unlock_inner =
	pixel_x >= 520 && pixel_x < 624 &&
	pixel_y >= 6 && pixel_y < 10;
wire time_digit = field_pixel(pixel_x[9:0], pixel_y[9:0], 10'd32, survival_bcd);
wire score_digit = field_pixel(pixel_x[9:0], pixel_y[9:0], 10'd288, score_bcd);
wire best_digit = field_pixel(pixel_x[9:0], pixel_y[9:0], 10'd544, high_score_bcd);
wire time_rule = pixel_y >= 472 && pixel_y < 475 && pixel_x >= 32 && pixel_x < 96;
wire score_rule = pixel_y >= 472 && pixel_y < 475 && pixel_x >= 288 && pixel_x < 352;
wire best_rule = pixel_y >= 472 && pixel_y < 475 && pixel_x >= 544 && pixel_x < 608;

reg [23:0] composed_pixel;
always @(*) begin
	composed_pixel = in_axis_tdata;
	if (in_ui)
		composed_pixel = UI_BG;
	if (hp_box)
		composed_pixel = hp_filled ? HP_COLOR : HP_EMPTY;
	if (unlock_border)
		composed_pixel = shoot_unlocked ? READY_COLOR : LOCKED_COLOR;
	if (unlock_inner)
		composed_pixel = UI_BG;
	if (time_digit || time_rule)
		composed_pixel = TIME_COLOR;
	if (score_digit || score_rule)
		composed_pixel = game_over && !blink_on ? UI_BG : SCORE_COLOR;
	if (best_digit || best_rule)
		composed_pixel = BEST_COLOR;
	if (game_over && pixel_y < 2)
		composed_pixel = OVER_COLOR;
end

reg [23:0] pixel_d;
reg [0:0] tuser_d;
reg tvalid_d;

assign in_axis_tready = out_axis_tready;
assign out_axis_tvalid = tvalid_d;
assign out_axis_tdata = pixel_d;
assign out_axis_tuser = tuser_d;

always @(posedge clk) begin
	if (!resetn) begin
		pixel_d <= 0;
		tuser_d <= 0;
		tvalid_d <= 0;
	end else if (out_axis_tready) begin
		tvalid_d <= in_axis_tvalid;
		if (fire) begin
			pixel_d <= composed_pixel;
			tuser_d <= in_axis_tuser;
		end
	end
end

always @(posedge clk) begin
	if (!resetn) begin
		blink_cnt <= 0;
		blink_on <= 1;
	end else if (fire && in_axis_tuser[0]) begin
		if (game_over) begin
			if (blink_cnt == 29) begin
				blink_cnt <= 0;
				blink_on <= !blink_on;
			end else begin
				blink_cnt <= blink_cnt + 1'b1;
			end
		end else begin
			blink_cnt <= 0;
			blink_on <= 1;
		end
	end
end

always @(posedge clk) begin
	if (!resetn) begin
		hcursor <= 0;
		vcursor <= 0;
	end else if (fire) begin
		if (in_axis_tuser[0]) begin
			hcursor <= 1;
			vcursor <= 0;
		end else if (hcursor == SVO_HOR_PIXELS - 1) begin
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
