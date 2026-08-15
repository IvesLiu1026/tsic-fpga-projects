`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"
`include "game/dino_defs.vh"

// One shared 1bpp message ROM serves every fixed label, digit and popup.
// This avoids synthesizing a separate font/string decoder for every field.
module dino_ui_layer #(
	`SVO_DEFAULT_PARAMS,
	parameter MESSAGE_FILE = "src/assets/dino_message_1bpp.mem"
) (
	input clk,
	input resetn,
	input [2:0] game_state,
	input menu_cursor,
	input [1:0] selected_skin,
	input [4:0] transition_timer,
	input [7:0] animation_phase,
	input [9:0] player_x,
	input [11:0] timer_bcd,
	input [11:0] score_bcd,
	input [11:0] high_score_bcd,
	input [3:0] shield_seconds,
	input [5:0] feedback_timer,
	input [2:0] feedback_kind,
	input feedback_negative,
	input [3:0] feedback_value,
	input btn_left,
	input btn_right,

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

localparam [4:0] MSG_DINO_GAME     = 5'd0;
localparam [4:0] MSG_PLAY          = 5'd1;
localparam [4:0] MSG_CHANGE_SKIN   = 5'd2;
localparam [4:0] MSG_START_SELECT  = 5'd3;
localparam [4:0] MSG_SELECT_SKIN   = 5'd4;
localparam [4:0] MSG_GREEN         = 5'd5;
localparam [4:0] MSG_ORANGE        = 5'd6;
localparam [4:0] MSG_BLUE          = 5'd7;
localparam [4:0] MSG_WHITE         = 5'd8;
localparam [4:0] MSG_ENTER_CONFIRM = 5'd9;
localparam [4:0] MSG_TIME          = 5'd10;
localparam [4:0] MSG_SCORE         = 5'd11;
localparam [4:0] MSG_BEST          = 5'd12;
localparam [4:0] MSG_SHIELD        = 5'd13;
localparam [4:0] MSG_PAUSED        = 5'd14;
localparam [4:0] MSG_GAME_OVER     = 5'd15;
localparam [4:0] MSG_ENTER_RETRY   = 5'd16;
localparam [4:0] MSG_SKILL_MENU    = 5'd17;
localparam [4:0] MSG_TIME_PLUS     = 5'd18;
localparam [4:0] MSG_DIGIT_0       = 5'd19;
localparam [4:0] MSG_PLUS          = 5'd29;
localparam [4:0] MSG_MINUS         = 5'd30;

localparam [23:0] COLOR_INK         = 24'hF7F4E8;
localparam [23:0] COLOR_MUTED       = 24'hB8AFA0;
localparam [23:0] COLOR_ACCENT      = 24'h42C8FF;
localparam [23:0] COLOR_ACCENT_DARK = 24'h1A668F;
localparam [23:0] COLOR_PANEL       = 24'h160F0B;
localparam [23:0] COLOR_DANGER      = 24'h3030FF;
localparam [23:0] COLOR_GOOD        = 24'h55E585;
localparam [23:0] COLOR_BLACK       = 24'h000000;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;
wire fire = in_axis_tvalid && in_axis_tready;
wire [`SVO_XYBITS-1:0] pixel_x = in_axis_tuser[0] ? 0 : hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = in_axis_tuser[0] ? 0 : vcursor;
wire play_view = game_state == `DINO_STATE_START ||
	game_state == `DINO_STATE_PLAY || game_state == `DINO_STATE_PAUSE ||
	game_state == `DINO_STATE_OVER_WIPE;

function [23:0] dim_color;
	input [23:0] color;
	begin
		dim_color = {2'b00, color[23:18], 2'b00, color[15:10], 2'b00, color[7:2]};
	end
endfunction

function [4:0] digit_message;
	input [3:0] digit;
	begin
		digit_message = digit <= 9 ? MSG_DIGIT_0 + digit : MSG_DIGIT_0;
	end
endfunction

reg [23:0] base_pixel;
reg text_hit;
reg [23:0] text_color;
reg [4:0] message_id;
reg [6:0] message_x;
reg [2:0] message_y;
reg [9:0] popup_y;
reg [9:0] popup_x;
wire [14:0] message_addr = {message_id, message_y, message_x};
wire message_bit;

rom #(
	.DATA_WIDTH(1),
	.ADDR_WIDTH(15),
	.DEPTH(32768),
	.INIT_FILE(MESSAGE_FILE)
) u_message_rom (
	.clk(clk),
	.addr(message_addr),
	.data(message_bit)
);

always @(*) begin
	base_pixel = in_axis_tdata;
	text_hit = 1'b0;
	text_color = COLOR_INK;
	message_id = MSG_DINO_GAME;
	message_x = 7'd0;
	message_y = 3'd0;
	popup_y = 10'd300;
	popup_x = player_x > 10'd520 ? 10'd520 : player_x;

	// Procedural panels, cursor and navigation feedback.
	if (play_view && (pixel_y < 10'd34 || pixel_y >= 10'd416))
		base_pixel = COLOR_PANEL;
	if (game_state == `DINO_STATE_TITLE && animation_phase[4] &&
		pixel_x >= 10'd238 && pixel_x < 10'd246 &&
		pixel_y >= (menu_cursor ? 10'd330 : 10'd272) &&
		pixel_y < (menu_cursor ? 10'd350 : 10'd300))
		base_pixel = COLOR_ACCENT;
	if (game_state == `DINO_STATE_SKIN &&
		((pixel_x >= 10'd182 && pixel_x < 10'd218) ||
		 (pixel_x >= 10'd422 && pixel_x < 10'd458)) &&
		pixel_y >= 10'd190 && pixel_y < 10'd222 &&
		((pixel_x[3:0] < pixel_y[3:0]) ^ pixel_x[5]))
		base_pixel = COLOR_ACCENT;
	if (play_view && ((btn_left && pixel_x < 10'd12) ||
		(btn_right && pixel_x >= 10'd628)))
		base_pixel = COLOR_ACCENT;

	if (game_state == `DINO_STATE_PAUSE) begin
		base_pixel = dim_color(in_axis_tdata);
		if (pixel_x >= 10'd160 && pixel_x < 10'd480 &&
			pixel_y >= 10'd164 && pixel_y < 10'd306) begin
			base_pixel = COLOR_PANEL;
			if (pixel_x < 10'd166 || pixel_x >= 10'd474 ||
				pixel_y < 10'd170 || pixel_y >= 10'd300)
				base_pixel = COLOR_ACCENT_DARK;
		end
	end else if (game_state == `DINO_STATE_OVER) begin
		base_pixel = dim_color(in_axis_tdata);
		if (pixel_x >= 10'd112 && pixel_x < 10'd528 &&
			pixel_y >= 10'd92 && pixel_y < 10'd386)
			base_pixel = COLOR_PANEL;
	end

	if (feedback_negative && feedback_timer != 0 && feedback_timer[2] &&
		(pixel_x < 10'd6 || pixel_x >= 10'd634 ||
		 pixel_y < 10'd6 || pixel_y >= 10'd410))
		base_pixel = COLOR_DANGER;

	// Fixed messages.  Each slot is 128x8 source pixels; 2x and 4x scaling
	// uses only coordinate bit selection.
	if (game_state == `DINO_STATE_TITLE) begin
		if (pixel_y >= 10'd44 && pixel_y < 10'd72 &&
			pixel_x >= 10'd212 && pixel_x < 10'd424) begin
			text_hit=1; message_id=MSG_DINO_GAME;
			message_x=(pixel_x-10'd212) >> 2; message_y=(pixel_y-10'd44) >> 2;
		end else if (pixel_y >= 10'd274 && pixel_y < 10'd302 &&
			pixel_x >= 10'd272 && pixel_x < 10'd364) begin
			text_hit=1; message_id=MSG_PLAY;
			message_x=(pixel_x-10'd272) >> 2; message_y=(pixel_y-10'd274) >> 2;
			text_color=menu_cursor ? COLOR_MUTED : COLOR_ACCENT;
		end else if (pixel_y >= 10'd332 && pixel_y < 10'd346 &&
			pixel_x >= 10'd254 && pixel_x < 10'd384) begin
			text_hit=1; message_id=MSG_CHANGE_SKIN;
			message_x=(pixel_x-10'd254) >> 1; message_y=(pixel_y-10'd332) >> 1;
			text_color=menu_cursor ? COLOR_ACCENT : COLOR_MUTED;
		end else if (pixel_y >= 10'd438 && pixel_y < 10'd452 &&
			pixel_x >= 10'd248 && pixel_x < 10'd390) begin
			text_hit=1; message_id=MSG_START_SELECT;
			message_x=(pixel_x-10'd248) >> 1; message_y=(pixel_y-10'd438) >> 1;
			text_color=COLOR_MUTED;
		end
	end else if (game_state == `DINO_STATE_SKIN) begin
		if (pixel_y >= 10'd44 && pixel_y < 10'd72 &&
			pixel_x >= 10'd188 && pixel_x < 10'd448) begin
			text_hit=1; message_id=MSG_SELECT_SKIN;
			message_x=(pixel_x-10'd188) >> 2; message_y=(pixel_y-10'd44) >> 2;
		end else if (pixel_y >= 10'd290 && pixel_y < 10'd318) begin
			text_hit=1; text_color=COLOR_ACCENT; message_y=(pixel_y-10'd290) >> 2;
			case (selected_skin)
				2'd0: begin message_id=MSG_GREEN; message_x=(pixel_x-10'd260) >> 2; text_hit=pixel_x>=10'd260 && pixel_x<10'd376; end
				2'd1: begin message_id=MSG_ORANGE; message_x=(pixel_x-10'd248) >> 2; text_hit=pixel_x>=10'd248 && pixel_x<10'd388; end
				2'd2: begin message_id=MSG_BLUE; message_x=(pixel_x-10'd272) >> 2; text_hit=pixel_x>=10'd272 && pixel_x<10'd364; end
				default: begin message_id=MSG_WHITE; message_x=(pixel_x-10'd260) >> 2; text_hit=pixel_x>=10'd260 && pixel_x<10'd376; end
			endcase
		end else if (pixel_y >= 10'd438 && pixel_y < 10'd452 &&
			pixel_x >= 10'd242 && pixel_x < 10'd396) begin
			text_hit=1; message_id=MSG_ENTER_CONFIRM; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd242) >> 1; message_y=(pixel_y-10'd438) >> 1;
		end
	end else if (game_state == `DINO_STATE_OVER) begin
		if (pixel_y >= 10'd122 && pixel_y < 10'd150 &&
			pixel_x >= 10'd212 && pixel_x < 10'd424) begin
			text_hit=1; message_id=MSG_GAME_OVER; text_color=COLOR_ACCENT;
			message_x=(pixel_x-10'd212) >> 2; message_y=(pixel_y-10'd122) >> 2;
		end else if (pixel_y >= 10'd218 && pixel_y < 10'd232 && pixel_x >= 10'd174 && pixel_x < 10'd232) begin
			text_hit=1; message_id=MSG_SCORE; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd174) >> 1; message_y=(pixel_y-10'd218) >> 1;
		end else if (pixel_y >= 10'd270 && pixel_y < 10'd284 && pixel_x >= 10'd174 && pixel_x < 10'd222) begin
			text_hit=1; message_id=MSG_BEST; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd174) >> 1; message_y=(pixel_y-10'd270) >> 1;
		end else if (pixel_y >= 10'd326 && pixel_y < 10'd340 &&
			pixel_x >= 10'd188 && pixel_x < 10'd318) begin
			text_hit=1; message_id=MSG_ENTER_RETRY; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd188) >> 1; message_y=(pixel_y-10'd326) >> 1;
		end else if (pixel_y >= 10'd352 && pixel_y < 10'd366 &&
			pixel_x >= 10'd200 && pixel_x < 10'd318) begin
			text_hit=1; message_id=MSG_SKILL_MENU; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd200) >> 1; message_y=(pixel_y-10'd352) >> 1;
		end
	end else if (play_view) begin
		if (game_state == `DINO_STATE_PAUSE &&
			pixel_y >= 10'd208 && pixel_y < 10'd236 &&
			pixel_x >= 10'd248 && pixel_x < 10'd388) begin
			text_hit=1; message_id=MSG_PAUSED; text_color=COLOR_ACCENT;
			message_x=(pixel_x-10'd248) >> 2; message_y=(pixel_y-10'd208) >> 2;
		end else if (pixel_y >= 10'd9 && pixel_y < 10'd23 && pixel_x >= 10'd16 && pixel_x < 10'd62) begin
			text_hit=1; message_id=MSG_TIME; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd16) >> 1; message_y=(pixel_y-10'd9) >> 1;
		end else if (pixel_y >= 10'd9 && pixel_y < 10'd23 && pixel_x >= 10'd226 && pixel_x < 10'd284) begin
			text_hit=1; message_id=MSG_SCORE; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd226) >> 1; message_y=(pixel_y-10'd9) >> 1;
		end else if (pixel_y >= 10'd9 && pixel_y < 10'd23 && pixel_x >= 10'd438 && pixel_x < 10'd486) begin
			text_hit=1; message_id=MSG_BEST; text_color=COLOR_MUTED;
			message_x=(pixel_x-10'd438) >> 1; message_y=(pixel_y-10'd9) >> 1;
		end else if (shield_seconds != 0 && pixel_y >= 10'd438 && pixel_y < 10'd452 &&
			pixel_x >= 10'd430 && pixel_x < 10'd500) begin
			text_hit=1; message_id=MSG_SHIELD; text_color=COLOR_ACCENT;
			message_x=(pixel_x-10'd430) >> 1; message_y=(pixel_y-10'd438) >> 1;
		end else if (feedback_timer != 0) begin
			popup_y = 10'd326 - (6'd30 - feedback_timer);
			if (pixel_y >= popup_y && pixel_y < popup_y + 10'd14) begin
				message_y=(pixel_y-popup_y) >> 1;
				if (feedback_kind == `DINO_TYPE_TIME &&
					pixel_x >= popup_x && pixel_x < popup_x + 10'd82) begin
					text_hit=1; message_id=MSG_TIME_PLUS; text_color=COLOR_GOOD;
					message_x=(pixel_x-popup_x) >> 1;
				end else if (feedback_kind == `DINO_TYPE_SHIELD &&
					pixel_x >= popup_x && pixel_x < popup_x + 10'd70) begin
					text_hit=1; message_id=MSG_SHIELD; text_color=COLOR_ACCENT;
					message_x=(pixel_x-popup_x) >> 1;
				end else if (feedback_kind < `DINO_TYPE_TIME) begin
					if (pixel_x >= popup_x+10'd20 && pixel_x < popup_x+10'd30) begin
						text_hit=1; message_id=feedback_negative ? MSG_MINUS : MSG_PLUS;
						message_x=(pixel_x-popup_x-10'd20) >> 1;
						text_color=feedback_negative ? COLOR_DANGER : COLOR_GOOD;
					end else if (pixel_x >= popup_x+10'd32 && pixel_x < popup_x+10'd42) begin
						text_hit=1; message_id=digit_message(feedback_value);
						message_x=(pixel_x-popup_x-10'd32) >> 1;
						text_color=feedback_negative ? COLOR_DANGER : COLOR_GOOD;
					end
				end
			end
		end
	end

	// Shared 4x three-digit fields for the HUD and result panel.
	if (play_view && pixel_y >= 10'd5 && pixel_y < 10'd33) begin
		if (pixel_x >= 10'd94 && pixel_x < 10'd114) begin text_hit=1; message_id=digit_message(timer_bcd[11:8]); message_x=(pixel_x-10'd94)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd118 && pixel_x < 10'd138) begin text_hit=1; message_id=digit_message(timer_bcd[7:4]); message_x=(pixel_x-10'd118)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd142 && pixel_x < 10'd162) begin text_hit=1; message_id=digit_message(timer_bcd[3:0]); message_x=(pixel_x-10'd142)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd314 && pixel_x < 10'd334) begin text_hit=1; message_id=digit_message(score_bcd[11:8]); message_x=(pixel_x-10'd314)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd338 && pixel_x < 10'd358) begin text_hit=1; message_id=digit_message(score_bcd[7:4]); message_x=(pixel_x-10'd338)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd362 && pixel_x < 10'd382) begin text_hit=1; message_id=digit_message(score_bcd[3:0]); message_x=(pixel_x-10'd362)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd506 && pixel_x < 10'd526) begin text_hit=1; message_id=digit_message(high_score_bcd[11:8]); message_x=(pixel_x-10'd506)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd530 && pixel_x < 10'd550) begin text_hit=1; message_id=digit_message(high_score_bcd[7:4]); message_x=(pixel_x-10'd530)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
		else if (pixel_x >= 10'd554 && pixel_x < 10'd574) begin text_hit=1; message_id=digit_message(high_score_bcd[3:0]); message_x=(pixel_x-10'd554)>>2; message_y=(pixel_y-10'd5)>>2; text_color=COLOR_INK; end
	end else if (game_state == `DINO_STATE_OVER && pixel_y >= 10'd202 && pixel_y < 10'd282) begin
		if (pixel_y < 10'd230) begin
			if (pixel_x>=10'd316 && pixel_x<10'd336) begin text_hit=1;message_id=digit_message(score_bcd[11:8]);message_x=(pixel_x-10'd316)>>2;message_y=(pixel_y-10'd202)>>2;text_color=COLOR_INK;end
			else if (pixel_x>=10'd340 && pixel_x<10'd360) begin text_hit=1;message_id=digit_message(score_bcd[7:4]);message_x=(pixel_x-10'd340)>>2;message_y=(pixel_y-10'd202)>>2;text_color=COLOR_INK;end
			else if (pixel_x>=10'd364 && pixel_x<10'd384) begin text_hit=1;message_id=digit_message(score_bcd[3:0]);message_x=(pixel_x-10'd364)>>2;message_y=(pixel_y-10'd202)>>2;text_color=COLOR_INK;end
		end else if (pixel_y >= 10'd254) begin
			if (pixel_x>=10'd316 && pixel_x<10'd336) begin text_hit=1;message_id=digit_message(high_score_bcd[11:8]);message_x=(pixel_x-10'd316)>>2;message_y=(pixel_y-10'd254)>>2;text_color=COLOR_INK;end
			else if (pixel_x>=10'd340 && pixel_x<10'd360) begin text_hit=1;message_id=digit_message(high_score_bcd[7:4]);message_x=(pixel_x-10'd340)>>2;message_y=(pixel_y-10'd254)>>2;text_color=COLOR_INK;end
			else if (pixel_x>=10'd364 && pixel_x<10'd384) begin text_hit=1;message_id=digit_message(high_score_bcd[3:0]);message_x=(pixel_x-10'd364)>>2;message_y=(pixel_y-10'd254)>>2;text_color=COLOR_INK;end
		end
	end

	// Low-cost dithered transitions.  START suppresses text behind black cells.
	if (game_state == `DINO_STATE_START && pixel_x[3:0] > transition_timer[3:0]) begin
		base_pixel = COLOR_BLACK;
		text_hit = 1'b0;
	end
	if (game_state == `DINO_STATE_OVER_WIPE && pixel_x[3:0] < transition_timer[3:0])
		base_pixel = dim_color(base_pixel);
end

reg text_hit_d;
reg [23:0] text_color_d;
reg [23:0] base_d;
reg [0:0] tuser_d;
reg tvalid_d;

assign in_axis_tready = out_axis_tready;
assign out_axis_tvalid = tvalid_d;
assign out_axis_tdata = text_hit_d && message_bit ? text_color_d : base_d;
assign out_axis_tuser = tuser_d;

always @(posedge clk) begin
	if (!resetn) begin
		text_hit_d <= 1'b0;
		text_color_d <= 0;
		base_d <= 0;
		tuser_d <= 0;
		tvalid_d <= 1'b0;
	end else if (out_axis_tready) begin
		tvalid_d <= in_axis_tvalid;
		if (fire) begin
			text_hit_d <= text_hit;
			text_color_d <= text_color;
			base_d <= base_pixel;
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
