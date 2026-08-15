`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module air_result_overlay #(
	`SVO_DEFAULT_PARAMS
) (
	input wire clk,
	input wire resetn,
	input wire show,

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

localparam [23:0] PANEL = 24'h100b09;
localparam [23:0] BORDER = 24'h6658ff;
localparam [23:0] TITLE = 24'hfff4e0;
localparam [23:0] ACCENT = 24'ha8f05c;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
reg [5:0] pulse;

wire fire = in_axis_tvalid && in_axis_tready;
wire [`SVO_XYBITS-1:0] pixel_x = hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = vcursor;

wire in_panel =
	pixel_x >= 10'd128 && pixel_x < 10'd512 &&
	pixel_y >= 10'd126 && pixel_y < 10'd354;
wire in_border =
	in_panel &&
	(pixel_x < 10'd134 || pixel_x >= 10'd506 ||
	 pixel_y < 10'd132 || pixel_y >= 10'd348);

function letter_pixel;
	input [1:0] letter;
	input [9:0] lx;
	input [9:0] ly;
	reg stroke;
	begin
		stroke = 0;
		if (lx < 36 && ly < 48) begin
			case (letter)
				0: stroke =
					lx < 6 || lx >= 30 || ly < 6 || ly >= 42;
				1: stroke =
					(ly < 30 && (lx < 6 || lx >= 30)) ||
					(ly >= 30 &&
					 ((lx >= ly - 30 && lx < ly - 24) ||
					  (lx >= 60 - ly && lx < 66 - ly)));
				2: stroke =
					lx < 6 || ly < 6 ||
					(ly >= 21 && ly < 27) || ly >= 42;
				3: stroke =
					lx < 6 || ly < 6 ||
					(ly >= 21 && ly < 27) ||
					(ly < 24 && lx >= 30) ||
					(ly >= 24 && lx >= ly - 2 && lx < ly + 4);
			endcase
		end
		letter_pixel = stroke;
	end
endfunction

wire title_o = letter_pixel(0, pixel_x - 10'd214, pixel_y - 10'd174);
wire title_v = letter_pixel(1, pixel_x - 10'd260, pixel_y - 10'd174);
wire title_e = letter_pixel(2, pixel_x - 10'd306, pixel_y - 10'd174);
wire title_r = letter_pixel(3, pixel_x - 10'd352, pixel_y - 10'd174);
wire title_pixel = title_o || title_v || title_e || title_r;
wire accent_line =
	pixel_y >= 10'd278 && pixel_y < 10'd282 &&
	pixel_x >= 10'd222 + pulse && pixel_x < 10'd418 - pulse;

function [23:0] dim_bgr888;
	input [23:0] c;
	begin
		dim_bgr888 = {2'b00, c[23:18], 2'b00, c[15:10], 2'b00, c[7:2]};
	end
endfunction

reg [23:0] composed_pixel;
always @(*) begin
	composed_pixel = show ? dim_bgr888(in_axis_tdata) : in_axis_tdata;
	if (show && in_panel)
		composed_pixel = PANEL;
	if (show && in_border)
		composed_pixel = BORDER;
	if (show && title_pixel)
		composed_pixel = TITLE;
	if (show && accent_line)
		composed_pixel = ACCENT;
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
		pulse <= 0;
	end else if (fire && in_axis_tuser[0]) begin
		if (pulse == 40)
			pulse <= 0;
		else
			pulse <= pulse + 1'b1;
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
