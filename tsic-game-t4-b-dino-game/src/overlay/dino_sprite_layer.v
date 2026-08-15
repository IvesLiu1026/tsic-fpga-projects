`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/dino_defs.vh"

module dino_sprite_layer #(
	`SVO_DEFAULT_PARAMS,
	parameter MAX_OBJ = 8,
	parameter LANE_BITS = 3,
	parameter OBJ_Y_BITS = 10,
	parameter SKIN_FILE = "src/assets/dino_skin_4bpp.mem",
	parameter OBJECT_FILE = "src/assets/dino_object_4bpp.mem"
) (
	input clk,
	input resetn,
	input [2:0] game_state,
	input [7:0] animation_phase,
	input [1:0] selected_skin,
	input [9:0] player_x,
	input player_dir,
	input [3:0] shield_seconds,
	input [5:0] feedback_timer,
	input feedback_negative,

	input [MAX_OBJ-1:0] obj_valid_bus,
	input [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus,
	input [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus,
	input [MAX_OBJ*3-1:0] obj_type_bus,

	input in_axis_tvalid,
	output in_axis_tready,
	input [SVO_BITS_PER_PIXEL-1:0] in_axis_tdata,
	input [0:0] in_axis_tuser,

	output out_axis_tvalid,
	input out_axis_tready,
	output [SVO_BITS_PER_PIXEL-1:0] out_axis_tdata,
	output [0:0] out_axis_tuser
);
`SVO_DECLS

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
wire fire = in_axis_tvalid && in_axis_tready;
wire [`SVO_XYBITS-1:0] pixel_x = in_axis_tuser[0] ? 0 : hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = in_axis_tuser[0] ? 0 : vcursor;

wire preview_view = game_state == `DINO_STATE_TITLE ||
	game_state == `DINO_STATE_SKIN;
wire show_player = game_state != `DINO_STATE_OVER;
wire show_objects = game_state == `DINO_STATE_START ||
	game_state == `DINO_STATE_PLAY || game_state == `DINO_STATE_PAUSE ||
	game_state == `DINO_STATE_OVER_WIPE;

wire [9:0] player_draw_x = preview_view ? 10'd256 : player_x;
wire [9:0] player_draw_y = game_state == `DINO_STATE_TITLE ? 10'd116 :
						   game_state == `DINO_STATE_SKIN ? 10'd136 :
						   `DINO_PLAYER_Y;
wire [9:0] player_draw_size = preview_view ? 10'd128 : 10'd64;
wire player_hit = show_player &&
	pixel_x >= player_draw_x && pixel_x < player_draw_x + player_draw_size &&
	pixel_y >= player_draw_y && pixel_y < player_draw_y + player_draw_size;
wire [9:0] player_local_x = pixel_x - player_draw_x;
wire [9:0] player_local_y = pixel_y - player_draw_y;
wire [4:0] player_src_x = preview_view ? player_local_x[6:2] : player_local_x[5:1];
wire [4:0] player_src_y = preview_view ? player_local_y[6:2] : player_local_y[5:1];
wire draw_dir = preview_view ? 1'b1 : player_dir;
wire [4:0] player_addr_x = draw_dir ? player_src_x : 5'd31 - player_src_x;
wire [11:0] player_addr = {selected_skin, player_src_y, player_addr_x};

wire shield_outer = !preview_view && shield_seconds != 0 &&
	pixel_x + 10'd4 >= player_draw_x &&
	pixel_x < player_draw_x + player_draw_size + 10'd4 &&
	pixel_y + 10'd4 >= player_draw_y &&
	pixel_y < player_draw_y + player_draw_size + 10'd4;
wire shield_inner = pixel_x >= player_draw_x + 10'd2 &&
	pixel_x < player_draw_x + player_draw_size - 10'd2 &&
	pixel_y >= player_draw_y + 10'd2 &&
	pixel_y < player_draw_y + player_draw_size - 10'd2;
wire shield_ring = shield_outer && !shield_inner && animation_phase[2];

function [9:0] lane_x;
	input [LANE_BITS-1:0] lane;
	begin
		lane_x = 10'd24 + lane * 10'd88;
	end
endfunction

integer obj_i;
reg obj_hit;
reg [2:0] obj_type_now;
reg [4:0] obj_local_x;
reg [4:0] obj_local_y;
reg [9:0] scan_x;
reg [9:0] scan_y;
always @(*) begin
	obj_hit = 1'b0;
	obj_type_now = 3'd0;
	obj_local_x = 5'd0;
	obj_local_y = 5'd0;
	scan_x = 10'd0;
	scan_y = 10'd0;
	for (obj_i = 0; obj_i < MAX_OBJ; obj_i = obj_i + 1) begin
		scan_x = lane_x(obj_lane_bus[obj_i*LANE_BITS +: LANE_BITS]);
		scan_y = obj_ypos_bus[obj_i*OBJ_Y_BITS +: OBJ_Y_BITS];
		if (!obj_hit && show_objects && obj_valid_bus[obj_i] &&
			pixel_x >= scan_x && pixel_x < scan_x + `DINO_OBJECT_W &&
			pixel_y >= scan_y && pixel_y < scan_y + `DINO_OBJECT_H) begin
			obj_hit = 1'b1;
			obj_type_now = obj_type_bus[obj_i*3 +: 3];
			obj_local_x = pixel_x - scan_x;
			obj_local_y = pixel_y - scan_y;
		end
	end
end

wire [3:0] obj_src_x = obj_local_x[4:1];
wire [3:0] obj_src_y = obj_local_y[4:1];
wire [10:0] obj_addr = {obj_type_now, obj_src_y, obj_src_x};
wire [3:0] player_index;
wire [3:0] object_index;

rom #(
	.DATA_WIDTH(4),
	.ADDR_WIDTH(12),
	.DEPTH(4096),
	.INIT_FILE(SKIN_FILE)
) u_skin_rom (
	.clk(clk),
	.addr(player_addr),
	.data(player_index)
);

rom #(
	.DATA_WIDTH(4),
	.ADDR_WIDTH(11),
	.DEPTH(2048),
	.INIT_FILE(OBJECT_FILE)
) u_object_rom (
	.clk(clk),
	.addr(obj_addr),
	.data(object_index)
);

// Palette values are BGR888.  The tables are intentionally constants rather
// than ROMs; they match tools/build_dino_assets.py and cost no BSRAM.
function [23:0] skin_palette;
	input [3:0] index;
	begin
		case (index)
			4'h1: skin_palette = 24'h171814;
			4'h2: skin_palette = 24'hEEF8FB;
			4'h3: skin_palette = 24'h396B00;
			4'h4: skin_palette = 24'h51A41E;
			4'h5: skin_palette = 24'h86DC57;
			4'h6: skin_palette = 24'h0047A5;
			4'h7: skin_palette = 24'h058DF5;
			4'h8: skin_palette = 24'h50D2FF;
			4'h9: skin_palette = 24'hA84A03;
			4'hA: skin_palette = 24'hFC8A07;
			4'hB: skin_palette = 24'hFFBF59;
			4'hC: skin_palette = 24'h60625C;
			4'hD: skin_palette = 24'hBCBFB9;
			4'hE: skin_palette = 24'hDCE2E2;
			4'hF: skin_palette = 24'h9ADCE9;
			default: skin_palette = 24'h000000;
		endcase
	end
endfunction

function [23:0] object_palette;
	input [3:0] index;
	begin
		case (index)
			4'h1: object_palette = 24'h0F0E16;
			4'h2: object_palette = 24'hE8F5F8;
			4'h3: object_palette = 24'h03196F;
			4'h4: object_palette = 24'h081BD9;
			4'h5: object_palette = 24'h0A4AFF;
			4'h6: object_palette = 24'h063258;
			4'h7: object_palette = 24'h0554A8;
			4'h8: object_palette = 24'h0267E3;
			4'h9: object_palette = 24'h04ADF6;
			4'hA: object_palette = 24'h4DE3FF;
			4'hB: object_palette = 24'h48594B;
			4'hC: object_palette = 24'h9BA49F;
			4'hD: object_palette = 24'h2CA029;
			4'hE: object_palette = 24'hD1D632;
			4'hF: object_palette = 24'hD3DCD7;
			default: object_palette = 24'h000000;
		endcase
	end
endfunction

reg obj_hit_d;
reg player_hit_d;
reg shield_ring_d;
reg hurt_flash_d;
reg [SVO_BITS_PER_PIXEL-1:0] bg_d;
reg [0:0] tuser_d;
reg tvalid_d;

wire [23:0] after_object = obj_hit_d && object_index != 0 ?
	object_palette(object_index) : bg_d;
wire [23:0] player_color = hurt_flash_d ? 24'h3535FF : skin_palette(player_index);
wire [23:0] after_shield = shield_ring_d ? 24'hFFE455 : after_object;
wire [23:0] final_color = player_hit_d && player_index != 0 ?
	player_color : after_shield;

assign in_axis_tready = out_axis_tready;
assign out_axis_tvalid = tvalid_d;
assign out_axis_tdata = final_color;
assign out_axis_tuser = tuser_d;

always @(posedge clk) begin
	if (!resetn) begin
		obj_hit_d <= 1'b0;
		player_hit_d <= 1'b0;
		shield_ring_d <= 1'b0;
		hurt_flash_d <= 1'b0;
		bg_d <= 0;
		tuser_d <= 0;
		tvalid_d <= 1'b0;
	end else if (out_axis_tready) begin
		tvalid_d <= in_axis_tvalid;
		if (fire) begin
			obj_hit_d <= obj_hit;
			player_hit_d <= player_hit;
			shield_ring_d <= shield_ring;
			hurt_flash_d <= feedback_negative && feedback_timer != 0 &&
				feedback_timer[2];
			bg_d <= in_axis_tdata;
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
