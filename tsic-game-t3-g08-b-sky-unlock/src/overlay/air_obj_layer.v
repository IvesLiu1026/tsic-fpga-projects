`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/game_defs.vh"

module air_obj_layer #(
	`SVO_DEFAULT_PARAMS,
	parameter MAX_ENEMY = 6,
	parameter MAX_PSHOT = 4,
	parameter MAX_ESHOT = 4
) (
	input wire clk,
	input wire resetn,

	input wire [9:0] player_x,
	input wire [9:0] player_y,
	input wire player_flash,
	input wire shoot_unlocked,

	input wire [MAX_ENEMY-1:0] enemy_valid_bus,
	input wire [MAX_ENEMY*10-1:0] enemy_x_bus,
	input wire [MAX_ENEMY*10-1:0] enemy_y_bus,

	input wire [MAX_PSHOT-1:0] pshot_valid_bus,
	input wire [MAX_PSHOT*10-1:0] pshot_x_bus,
	input wire [MAX_PSHOT*10-1:0] pshot_y_bus,

	input wire [MAX_ESHOT-1:0] eshot_valid_bus,
	input wire [MAX_ESHOT*10-1:0] eshot_x_bus,
	input wire [MAX_ESHOT*10-1:0] eshot_y_bus,

	input wire pickup_valid,
	input wire [9:0] pickup_x,
	input wire [9:0] pickup_y,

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

localparam [23:0] PLAYER_LOCKED = 24'hffca54;
localparam [23:0] PLAYER_READY = 24'ha8f05c;
localparam [23:0] PLAYER_CORE = 24'hf7ffff;
localparam [23:0] ENEMY_BODY = 24'h6658ff;
localparam [23:0] ENEMY_CORE = 24'hb8c8ff;
localparam [23:0] PICKUP_BODY = 24'h5ad8ff;
localparam [23:0] PICKUP_CORE = 24'hd8ffff;
localparam [23:0] PSHOT_EDGE = 24'hfff0a0;
localparam [23:0] PSHOT_CORE = 24'hffffff;
localparam [23:0] ESHOT_EDGE = 24'h388cff;
localparam [23:0] ESHOT_CORE = 24'h90d8ff;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;

wire fire = in_axis_tvalid && in_axis_tready;
// hcursor/vcursor already wrap to (0,0) after the final pixel.  Feeding
// tuser into every object comparison creates a needless high-fanout path.
wire [`SVO_XYBITS-1:0] pixel_x = hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = vcursor;

wire [9:0] player_lx = pixel_x[9:0] - player_x;
wire [9:0] player_ly = pixel_y[9:0] - player_y;
wire player_box = player_lx < `PLAYER_W && player_ly < `PLAYER_H;
wire player_body =
	player_box && player_lx >= 10'd13 && player_lx < 10'd19;
wire player_wing =
	player_box && player_ly >= 10'd14 && player_ly < 10'd23 &&
	player_lx >= 10'd4 && player_lx < 10'd28;
wire player_tail =
	player_box && player_ly >= 10'd24 &&
	player_lx >= 10'd9 && player_lx < 10'd23;
wire player_nose =
	player_box && player_ly < 10'd14 &&
	player_lx >= 10'd15 - player_ly &&
	player_lx <= 10'd16 + player_ly;
wire player_opaque =
	!player_flash &&
	(player_body || player_wing || player_tail || player_nose);
wire player_core =
	player_opaque &&
	player_lx >= 10'd15 && player_lx < 10'd17 &&
	player_ly >= 10'd7 && player_ly < 10'd24;

integer enemy_i;
reg enemy_hit;
reg [9:0] enemy_lx;
reg [9:0] enemy_ly;
reg [9:0] enemy_scan_x;
reg [9:0] enemy_scan_y;
always @(*) begin
	enemy_hit = 0;
	enemy_lx = 0;
	enemy_ly = 0;
	enemy_scan_x = 0;
	enemy_scan_y = 0;
	for (enemy_i = 0; enemy_i < MAX_ENEMY; enemy_i = enemy_i + 1) begin
		enemy_scan_x = enemy_x_bus[enemy_i*10 +: 10];
		enemy_scan_y = enemy_y_bus[enemy_i*10 +: 10];
		if (!enemy_hit && enemy_valid_bus[enemy_i] &&
			pixel_x[9:0] - enemy_scan_x < `ENEMY_W &&
			pixel_y[9:0] - enemy_scan_y < `ENEMY_H) begin
			enemy_hit = 1;
			enemy_lx = pixel_x[9:0] - enemy_scan_x;
			enemy_ly = pixel_y[9:0] - enemy_scan_y;
		end
	end
end

wire enemy_body_shape =
	enemy_hit &&
	enemy_lx >= 10'd13 && enemy_lx < 10'd19;
wire enemy_wing_shape =
	enemy_hit && enemy_ly >= 10'd9 && enemy_ly < 10'd18 &&
	enemy_lx >= 10'd3 && enemy_lx < 10'd29;
wire enemy_tail_shape =
	enemy_hit && enemy_ly < 10'd8 &&
	enemy_lx >= 10'd9 && enemy_lx < 10'd23;
wire enemy_nose_shape =
	enemy_hit && enemy_ly >= 10'd18 &&
	enemy_lx >= enemy_ly - 10'd18 &&
	enemy_lx < 10'd32 - (enemy_ly - 10'd18);
wire enemy_opaque =
	enemy_body_shape || enemy_wing_shape ||
	enemy_tail_shape || enemy_nose_shape;
wire enemy_core =
	enemy_opaque && enemy_lx >= 10'd15 && enemy_lx < 10'd17;

integer pshot_i;
reg pshot_hit;
reg [9:0] pshot_lx;
reg [9:0] pshot_scan_x;
reg [9:0] pshot_scan_y;
always @(*) begin
	pshot_hit = 0;
	pshot_lx = 0;
	pshot_scan_x = 0;
	pshot_scan_y = 0;
	for (pshot_i = 0; pshot_i < MAX_PSHOT; pshot_i = pshot_i + 1) begin
		pshot_scan_x = pshot_x_bus[pshot_i*10 +: 10];
		pshot_scan_y = pshot_y_bus[pshot_i*10 +: 10];
		if (!pshot_hit && pshot_valid_bus[pshot_i] &&
			pixel_x[9:0] - pshot_scan_x < `PLAYER_SHOT_W &&
			pixel_y[9:0] - pshot_scan_y < `PLAYER_SHOT_H) begin
			pshot_hit = 1;
			pshot_lx = pixel_x[9:0] - pshot_scan_x;
		end
	end
end

integer eshot_i;
reg eshot_hit;
reg [9:0] eshot_lx;
reg [9:0] eshot_scan_x;
reg [9:0] eshot_scan_y;
always @(*) begin
	eshot_hit = 0;
	eshot_lx = 0;
	eshot_scan_x = 0;
	eshot_scan_y = 0;
	for (eshot_i = 0; eshot_i < MAX_ESHOT; eshot_i = eshot_i + 1) begin
		eshot_scan_x = eshot_x_bus[eshot_i*10 +: 10];
		eshot_scan_y = eshot_y_bus[eshot_i*10 +: 10];
		if (!eshot_hit && eshot_valid_bus[eshot_i] &&
			pixel_x[9:0] - eshot_scan_x < `ENEMY_SHOT_W &&
			pixel_y[9:0] - eshot_scan_y < `ENEMY_SHOT_H) begin
			eshot_hit = 1;
			eshot_lx = pixel_x[9:0] - eshot_scan_x;
		end
	end
end

wire [9:0] pickup_lx = pixel_x[9:0] - pickup_x;
wire [9:0] pickup_ly = pixel_y[9:0] - pickup_y;
wire pickup_box =
	pickup_valid &&
	pickup_lx < `PICKUP_W &&
	pickup_ly < `PICKUP_H;
wire pickup_diamond =
	pickup_box &&
	(
		(pickup_lx + pickup_ly >= 10'd10 &&
		 pickup_lx + pickup_ly <= 10'd36) &&
		(pickup_lx + (10'd23 - pickup_ly) >= 10'd10 &&
		 pickup_lx + (10'd23 - pickup_ly) <= 10'd36)
	);
wire pickup_core =
	pickup_diamond &&
	((pickup_lx >= 10'd10 && pickup_lx < 10'd14) ||
	 (pickup_ly >= 10'd10 && pickup_ly < 10'd14));

reg [23:0] composed_pixel;
always @(*) begin
	composed_pixel = in_axis_tdata;
	if (pickup_diamond)
		composed_pixel = pickup_core ? PICKUP_CORE : PICKUP_BODY;
	if (enemy_opaque)
		composed_pixel = enemy_core ? ENEMY_CORE : ENEMY_BODY;
	if (eshot_hit)
		composed_pixel =
			eshot_lx >= 2 && eshot_lx < 4 ? ESHOT_CORE : ESHOT_EDGE;
	if (pshot_hit)
		composed_pixel =
			pshot_lx >= 1 && pshot_lx < 3 ? PSHOT_CORE : PSHOT_EDGE;
	if (player_opaque)
		composed_pixel =
			player_core ? PLAYER_CORE :
			(shoot_unlocked ? PLAYER_READY : PLAYER_LOCKED);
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
