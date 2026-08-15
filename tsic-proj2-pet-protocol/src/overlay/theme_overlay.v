`timescale 1ns / 1ps
`include "hdmi/svo_defines.vh"

module theme_overlay #(
	`SVO_DEFAULT_PARAMS
) (
	input clk,
	input resetn,

	input [2:0] ui_state,
	input [2:0] sector,
	input [1:0] reward_cursor,
	input [9:0] score_value,
	input [11:0] timer_bcd,
	input [11:0] score_bcd,
	input [11:0] high_score_bcd,
	input [11:0] rank2_bcd,
	input [11:0] rank3_bcd,
	input [2:0] skill_charge,
	input [7:0] skill_timer,
	input skill_on,
	input [2:0] combo_chain,
	input [1:0] code_step,
	input [1:0] style_event,
	input [4:0] style_timer,
	input [1:0] feedback_kind,
	input feedback_negative,
	input [7:0] feedback_bcd,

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

localparam S_TITLE  = 3'd0;
localparam S_PLAY   = 3'd1;
localparam S_REWARD = 3'd2;
localparam S_RESULT = 3'd3;
localparam S_BOARD  = 3'd4;

localparam FEEDBACK_SCORE = 0;
localparam FEEDBACK_TIME = 1;
localparam FEEDBACK_ENERGY = 2;

// BGR888 late-80s cabinet palette: hard contrast, warm accents, no glow.
localparam [23:0] PAPER      = 24'hD7E4E7;
localparam [23:0] PAPER_DEEP = 24'hA8BAC4;
localparam [23:0] INK        = 24'h151114;
localparam [23:0] PANEL      = 24'h2B2429;
localparam [23:0] MUTED      = 24'h76807B;
localparam [23:0] RED        = 24'h3C3C69;
localparam [23:0] YELLOW     = 24'h4FA8D4;
localparam [23:0] MINT       = 24'h789B6F;
localparam [23:0] BLUE       = 24'h9C754E;
localparam [23:0] WHITE      = 24'hE8EFF1;

localparam [4:0] G_SPACE = 5'd10;
localparam [4:0] G_A = 5'd11;
localparam [4:0] G_B = 5'd12;
localparam [4:0] G_C = 5'd13;
localparam [4:0] G_D = 5'd14;
localparam [4:0] G_E = 5'd15;
localparam [4:0] G_F = 5'd16;
localparam [4:0] G_G = 5'd17;
localparam [4:0] G_H = 5'd18;
localparam [4:0] G_I = 5'd19;
localparam [4:0] G_K = 5'd20;
localparam [4:0] G_L = 5'd21;
localparam [4:0] G_M = 5'd22;
localparam [4:0] G_N = 5'd23;
localparam [4:0] G_O = 5'd24;
localparam [4:0] G_P = 5'd25;
localparam [4:0] G_R = 5'd26;
localparam [4:0] G_S = 5'd27;
localparam [4:0] G_T = 5'd28;
localparam [4:0] G_U = 5'd29;
localparam [4:0] G_V = 5'd30;
localparam [4:0] G_J = 5'd31;

localparam [4:0] TXT_TSIC        = 5'd0;
localparam [4:0] TXT_PROJECT     = 5'd1;
localparam [4:0] TXT_SKILL_RUN   = 5'd2;
localparam [4:0] TXT_PRESS_START = 5'd3;
localparam [4:0] TXT_STAGE       = 5'd4;
localparam [4:0] TXT_SCORE       = 5'd5;
localparam [4:0] TXT_BEST        = 5'd6;
localparam [4:0] TXT_TIME        = 5'd7;
localparam [4:0] TXT_OVER        = 5'd8;
localparam [4:0] TXT_STAGE_CLEAR = 5'd9;
localparam [4:0] TXT_BOUNCE      = 5'd10;
localparam [4:0] TXT_COUNTER     = 5'd11;
localparam [4:0] TXT_TECH_ONLINE = 5'd12;
localparam [4:0] TXT_CONTINUE    = 5'd13;
localparam [4:0] TXT_BEST_RUN    = 5'd14;
localparam [4:0] TXT_26          = 5'd15;
localparam [4:0] TXT_RUSH        = 5'd16;
localparam [4:0] TXT_CHAIN       = 5'd17;
localparam [4:0] TXT_CODE        = 5'd18;
localparam [4:0] TXT_OVERCLOCK   = 5'd19;
localparam [4:0] TXT_PEAK        = 5'd20;
localparam [4:0] TXT_RUN_COMPLETE = 5'd21;
localparam [4:0] TXT_COMBO       = 5'd22;

reg [`SVO_XYBITS-1:0] hcursor;
reg [`SVO_XYBITS-1:0] vcursor;

wire fire = in_axis_tvalid && in_axis_tready;
wire [`SVO_XYBITS-1:0] pixel_x = hcursor;
wire [`SVO_XYBITS-1:0] pixel_y = vcursor;
wire [23:0] feedback_color = feedback_kind == FEEDBACK_TIME ? BLUE :
	feedback_kind == FEEDBACK_ENERGY ? YELLOW :
	feedback_negative ? RED : MINT;

function [4:0] text_glyph;
	input [4:0] tid;
	input [3:0] idx;
	begin
		text_glyph = G_SPACE;
		case (tid)
			TXT_TSIC: case (idx)
				0: text_glyph = G_T; 1: text_glyph = G_S;
				2: text_glyph = G_I; 3: text_glyph = G_C;
				default: text_glyph = G_SPACE;
			endcase
			TXT_PROJECT: case (idx)
				0: text_glyph = G_P; 1: text_glyph = G_R; 2: text_glyph = G_O;
				3: text_glyph = G_J; 4: text_glyph = G_E; 5: text_glyph = G_C;
				6: text_glyph = G_T;
				default: text_glyph = G_SPACE;
			endcase
			TXT_SKILL_RUN: case (idx)
				0: text_glyph = G_S; 1: text_glyph = G_K; 2: text_glyph = G_I;
				3: text_glyph = G_L; 4: text_glyph = G_L; 5: text_glyph = G_SPACE;
				6: text_glyph = G_R; 7: text_glyph = G_U; 8: text_glyph = G_N;
				default: text_glyph = G_SPACE;
			endcase
			TXT_PRESS_START: case (idx)
				0: text_glyph = G_P; 1: text_glyph = G_R; 2: text_glyph = G_E;
				3: text_glyph = G_S; 4: text_glyph = G_S; 5: text_glyph = G_SPACE;
				6: text_glyph = G_A; 7: text_glyph = G_C; 8: text_glyph = G_T;
				9: text_glyph = G_I; 10: text_glyph = G_O; 11: text_glyph = G_N;
				default: text_glyph = G_SPACE;
			endcase
			TXT_STAGE: case (idx)
				0: text_glyph = G_S; 1: text_glyph = G_T; 2: text_glyph = G_A;
				3: text_glyph = G_G; 4: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_SCORE: case (idx)
				0: text_glyph = G_S; 1: text_glyph = G_C; 2: text_glyph = G_O;
				3: text_glyph = G_R; 4: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_BEST: case (idx)
				0: text_glyph = G_B; 1: text_glyph = G_E; 2: text_glyph = G_S;
				3: text_glyph = G_T;
				default: text_glyph = G_SPACE;
			endcase
			TXT_TIME: case (idx)
				0: text_glyph = G_T; 1: text_glyph = G_I; 2: text_glyph = G_M;
				3: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_OVER: case (idx)
				0: text_glyph = G_O; 1: text_glyph = G_V;
				2: text_glyph = G_E; 3: text_glyph = G_R;
				default: text_glyph = G_SPACE;
			endcase
			TXT_STAGE_CLEAR: case (idx)
				0: text_glyph = G_S; 1: text_glyph = G_T; 2: text_glyph = G_A;
				3: text_glyph = G_G; 4: text_glyph = G_E; 5: text_glyph = G_SPACE;
				6: text_glyph = G_C; 7: text_glyph = G_L; 8: text_glyph = G_E;
				9: text_glyph = G_A; 10: text_glyph = G_R;
				default: text_glyph = G_SPACE;
			endcase
			TXT_BOUNCE: case (idx)
				0: text_glyph = G_B; 1: text_glyph = G_O; 2: text_glyph = G_U;
				3: text_glyph = G_N; 4: text_glyph = G_C; 5: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_COUNTER: case (idx)
				0: text_glyph = G_C; 1: text_glyph = G_O; 2: text_glyph = G_U;
				3: text_glyph = G_N; 4: text_glyph = G_T; 5: text_glyph = G_E;
				6: text_glyph = G_R;
				default: text_glyph = G_SPACE;
			endcase
			TXT_TECH_ONLINE: case (idx)
				0: text_glyph = G_T; 1: text_glyph = G_E; 2: text_glyph = G_C;
				3: text_glyph = G_H; 4: text_glyph = G_SPACE; 5: text_glyph = G_O;
				6: text_glyph = G_N; 7: text_glyph = G_L; 8: text_glyph = G_I;
				9: text_glyph = G_N; 10: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_CONTINUE: case (idx)
				0: text_glyph = G_C; 1: text_glyph = G_O; 2: text_glyph = G_N;
				3: text_glyph = G_T; 4: text_glyph = G_I; 5: text_glyph = G_N;
				6: text_glyph = G_U; 7: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_BEST_RUN: case (idx)
				0: text_glyph = G_B; 1: text_glyph = G_E; 2: text_glyph = G_S;
				3: text_glyph = G_T; 4: text_glyph = G_SPACE; 5: text_glyph = G_R;
				6: text_glyph = G_U; 7: text_glyph = G_N;
				default: text_glyph = G_SPACE;
			endcase
			TXT_26: case (idx)
				0: text_glyph = 5'd2; 1: text_glyph = 5'd6;
				default: text_glyph = G_SPACE;
			endcase
			TXT_RUSH: case (idx)
				0: text_glyph = G_R; 1: text_glyph = G_U;
				2: text_glyph = G_S; 3: text_glyph = G_H;
				default: text_glyph = G_SPACE;
			endcase
			TXT_CHAIN: case (idx)
				0: text_glyph = G_C; 1: text_glyph = G_H; 2: text_glyph = G_A;
				3: text_glyph = G_I; 4: text_glyph = G_N;
				default: text_glyph = G_SPACE;
			endcase
			TXT_CODE: case (idx)
				0: text_glyph = G_C; 1: text_glyph = G_O;
				2: text_glyph = G_D; 3: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_OVERCLOCK: case (idx)
				0: text_glyph = G_O; 1: text_glyph = G_V; 2: text_glyph = G_E;
				3: text_glyph = G_R; 4: text_glyph = G_C; 5: text_glyph = G_L;
				6: text_glyph = G_O; 7: text_glyph = G_C; 8: text_glyph = G_K;
				default: text_glyph = G_SPACE;
			endcase
			TXT_PEAK: case (idx)
				0: text_glyph = G_P; 1: text_glyph = G_E;
				2: text_glyph = G_A; 3: text_glyph = G_K;
				default: text_glyph = G_SPACE;
			endcase
			TXT_RUN_COMPLETE: case (idx)
				0: text_glyph = G_R; 1: text_glyph = G_U; 2: text_glyph = G_N;
				3: text_glyph = G_SPACE; 4: text_glyph = G_C; 5: text_glyph = G_O;
				6: text_glyph = G_M; 7: text_glyph = G_P; 8: text_glyph = G_L;
				9: text_glyph = G_E; 10: text_glyph = G_T; 11: text_glyph = G_E;
				default: text_glyph = G_SPACE;
			endcase
			TXT_COMBO: case (idx)
				0: text_glyph = G_C; 1: text_glyph = G_O; 2: text_glyph = G_M;
				3: text_glyph = G_B; 4: text_glyph = G_O;
				default: text_glyph = G_SPACE;
			endcase
			default: text_glyph = G_SPACE;
		endcase
	end
endfunction

// {hit, character index, local x}; supports strings up to 12 characters.
function [10:0] glyph_col;
	input [`SVO_XYBITS-1:0] px;
	input [9:0] base;
	input [9:0] stride;
	input [9:0] gw;
	input [3:0] nchars;
	integer i;
	reg [9:0] cleft;
	reg [5:0] lx;
	begin
		glyph_col = 0;
		for (i = 0; i < 12; i = i + 1) begin
			if (i < nchars) begin
				cleft = base + i * stride;
				if (px >= cleft && px < cleft + gw) begin
					lx = px - cleft;
					glyph_col = {1'b1, i[3:0], lx};
				end
			end
		end
	end
endfunction

reg glyph_hit;
reg [4:0] glyph;
reg [2:0] font_x;
reg [3:0] font_y;
reg [23:0] text_color;
reg [10:0] gc;
reg [3:0] ci;

always @(*) begin
	glyph_hit = 0;
	glyph = G_SPACE;
	font_x = 0;
	font_y = 0;
	text_color = INK;
	gc = 0;
	ci = 0;

	if (ui_state == S_TITLE) begin
		if (pixel_y >= 58 && pixel_y < 106) begin
			gc = glyph_col(pixel_x, 52, 28, 24, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_TSIC, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 58) >> 2; text_color = PAPER; end
		end
		if (!glyph_hit && pixel_y >= 118 && pixel_y < 166) begin
			gc = glyph_col(pixel_x, 52, 28, 24, 7);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_PROJECT, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 118) >> 2; text_color = YELLOW; end
		end
		if (!glyph_hit && pixel_y >= 190 && pixel_y < 214) begin
			gc = glyph_col(pixel_x, 58, 14, 12, 9);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_SKILL_RUN, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 190) >> 1; text_color = PAPER; end
		end
		if (!glyph_hit && pixel_y >= 360 && pixel_y < 384) begin
			gc = glyph_col(pixel_x, 68, 14, 12, 12);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_PRESS_START, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 360) >> 1; text_color = reward_cursor == 0 ? INK : PAPER; end
		end
		if (!glyph_hit && pixel_y >= 360 && pixel_y < 384) begin
			gc = glyph_col(pixel_x, 292, 14, 12, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_BEST, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 360) >> 1; text_color = reward_cursor == 1 ? INK : PAPER; end
		end
		if (!glyph_hit && pixel_y >= 24 && pixel_y < 72) begin
			gc = glyph_col(pixel_x, 536, 28, 24, 2);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_26, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 24) >> 2; text_color = YELLOW; end
		end
	end else if (ui_state == S_PLAY) begin
		if (pixel_y >= 7 && pixel_y < 19) begin
			gc = glyph_col(pixel_x, 16, 7, 6, 9);
			if (gc[10]) begin
				glyph_hit = 1;
				glyph = text_glyph(
					sector == 1 ? TXT_RUSH : sector == 2 ? TXT_CHAIN :
					sector == 3 ? TXT_CODE : TXT_OVERCLOCK,
					gc[9:6]
				);
				font_x = gc[5:0]; font_y = pixel_y - 7;
				text_color = sector == 2 && combo_chain == 5 ? YELLOW : PAPER;
			end
		end
		if (!glyph_hit && pixel_y >= 7 && pixel_y < 19) begin
			gc = glyph_col(pixel_x, 150, 7, 6, 5);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_SCORE, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 7; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 7 && pixel_y < 19) begin
			gc = glyph_col(pixel_x, 320, 7, 6, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_BEST, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 7; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 7 && pixel_y < 19) begin
			gc = glyph_col(pixel_x, 500, 7, 6, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_TIME, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 7; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 27 && pixel_y < 51 && pixel_x >= 16 && pixel_x < 28) begin
			glyph_hit = 1; glyph = {2'b00, sector}; font_x = (pixel_x - 16) >> 1; font_y = (pixel_y - 27) >> 1; text_color = MINT;
		end
		if (!glyph_hit && pixel_y >= 27 && pixel_y < 51) begin
			gc = glyph_col(pixel_x, 150, 16, 12, 3);
			if (gc[10]) begin
				ci = gc[9:6]; glyph_hit = 1;
				case (ci) 0: glyph = {1'b0, score_bcd[11:8]}; 1: glyph = {1'b0, score_bcd[7:4]}; default: glyph = {1'b0, score_bcd[3:0]}; endcase
				font_x = gc[5:0] >> 1; font_y = (pixel_y - 27) >> 1;
				text_color = style_timer > 24 && feedback_kind == FEEDBACK_SCORE ?
					(feedback_negative ? RED : MINT) : YELLOW;
			end
		end
		if (!glyph_hit && pixel_y >= 27 && pixel_y < 51) begin
			gc = glyph_col(pixel_x, 320, 16, 12, 3);
			if (gc[10]) begin
				ci = gc[9:6]; glyph_hit = 1;
				case (ci) 0: glyph = {1'b0, high_score_bcd[11:8]}; 1: glyph = {1'b0, high_score_bcd[7:4]}; default: glyph = {1'b0, high_score_bcd[3:0]}; endcase
				font_x = gc[5:0] >> 1; font_y = (pixel_y - 27) >> 1; text_color = PAPER;
			end
		end
		if (!glyph_hit && pixel_y >= 27 && pixel_y < 51) begin
			gc = glyph_col(pixel_x, 500, 16, 12, 3);
			if (gc[10]) begin
				ci = gc[9:6]; glyph_hit = 1;
				case (ci) 0: glyph = {1'b0, timer_bcd[11:8]}; 1: glyph = {1'b0, timer_bcd[7:4]}; default: glyph = {1'b0, timer_bcd[3:0]}; endcase
				font_x = gc[5:0] >> 1; font_y = (pixel_y - 27) >> 1; text_color = PAPER;
			end
		end
		if (!glyph_hit && pixel_y >= 452 && pixel_y < 464) begin
			gc = glyph_col(pixel_x, 18, 7, 6, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_OVER, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 452; text_color = skill_on ? INK : PAPER; end
		end
		if (!glyph_hit && pixel_y >= 452 && pixel_y < 464) begin
			gc = glyph_col(pixel_x, 116, 7, 6, 5);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_COMBO, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 452; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 452 && pixel_y < 464 && pixel_x >= 158 && pixel_x < 164) begin
			glyph_hit = 1; glyph = {2'b00, combo_chain}; font_x = pixel_x - 158; font_y = pixel_y - 452; text_color = YELLOW;
		end
		if (!glyph_hit && style_timer != 0 && style_event != 0 &&
			pixel_y >= 76 && pixel_y < 100) begin
			gc = glyph_col(pixel_x,
				style_event == 1 ? 292 : style_event == 2 ? 278 : 271,
				14, 12, style_event == 1 ? 4 : style_event == 2 ? 6 : 7);
			if (gc[10]) begin
				glyph_hit = 1;
				glyph = text_glyph(style_event == 1 ? TXT_PEAK : style_event == 2 ? TXT_BOUNCE : TXT_COUNTER, gc[9:6]);
				font_x = gc[5:0] >> 1; font_y = (pixel_y - 76) >> 1; text_color = YELLOW;
			end
		end
	end else if (ui_state == S_REWARD) begin
		if (pixel_y >= 48 && pixel_y < 96) begin
			gc = glyph_col(pixel_x, 166, 28, 24, 11);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_STAGE_CLEAR, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 48) >> 2; text_color = PAPER; end
		end
		if (!glyph_hit && pixel_y >= 168 && pixel_y < 192) begin
			gc = glyph_col(pixel_x, 243, 14, 12, 11);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_TECH_ONLINE, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 168) >> 1; text_color = MINT; end
		end
		if (!glyph_hit && pixel_y >= 232 && pixel_y < 280) begin
			gc = glyph_col(pixel_x, sector == 1 ? 236 : sector == 2 ? 222 : 194,
				28, 24, sector == 1 ? 6 : sector == 2 ? 7 : 9);
			if (gc[10]) begin
				glyph_hit = 1;
				glyph = text_glyph(sector == 1 ? TXT_BOUNCE : sector == 2 ? TXT_COUNTER : TXT_OVERCLOCK, gc[9:6]);
				font_x = gc[5:0] >> 2; font_y = (pixel_y - 232) >> 2; text_color = YELLOW;
			end
		end
		if (!glyph_hit && pixel_y >= 408 && pixel_y < 432) begin
			gc = glyph_col(pixel_x, 264, 14, 12, 8);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_CONTINUE, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 408) >> 1; text_color = INK; end
		end
	end else if (ui_state == S_RESULT) begin
		if (pixel_y >= 54 && pixel_y < 102) begin
			gc = glyph_col(pixel_x, 248, 28, 24, 12);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_RUN_COMPLETE, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 54) >> 2; text_color = PAPER; end
		end
		if (!glyph_hit && pixel_y >= 154 && pixel_y < 166) begin
			gc = glyph_col(pixel_x, 258, 7, 6, 5);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_SCORE, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 154; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 178 && pixel_y < 226) begin
			gc = glyph_col(pixel_x, 258, 32, 24, 3);
			if (gc[10]) begin
				ci = gc[9:6]; glyph_hit = 1;
				case (ci) 0: glyph = {1'b0, score_bcd[11:8]}; 1: glyph = {1'b0, score_bcd[7:4]}; default: glyph = {1'b0, score_bcd[3:0]}; endcase
				font_x = gc[5:0] >> 2; font_y = (pixel_y - 178) >> 2; text_color = YELLOW;
			end
		end
		if (!glyph_hit && pixel_y >= 260 && pixel_y < 272) begin
			gc = glyph_col(pixel_x, 258, 7, 6, 4);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_BEST, gc[9:6]); font_x = gc[5:0]; font_y = pixel_y - 260; text_color = MUTED; end
		end
		if (!glyph_hit && pixel_y >= 284 && pixel_y < 332) begin
			gc = glyph_col(pixel_x, 258, 32, 24, 3);
			if (gc[10]) begin
				ci = gc[9:6]; glyph_hit = 1;
				case (ci) 0: glyph = {1'b0, high_score_bcd[11:8]}; 1: glyph = {1'b0, high_score_bcd[7:4]}; default: glyph = {1'b0, high_score_bcd[3:0]}; endcase
				font_x = gc[5:0] >> 2; font_y = (pixel_y - 284) >> 2; text_color = PAPER;
			end
		end
		if (!glyph_hit && pixel_y >= 394 && pixel_y < 418) begin
			gc = glyph_col(pixel_x, 292, 14, 12, 12);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_PRESS_START, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 394) >> 1; text_color = WHITE; end
		end
		if (!glyph_hit && pixel_y >= 150 && pixel_y < 246 && pixel_x >= 94 && pixel_x < 142) begin
			glyph_hit = 1;
			glyph = score_value >= 200 ? G_S : score_value >= 120 ? G_A : score_value >= 70 ? G_B : score_value >= 30 ? G_C : G_D;
			font_x = (pixel_x - 94) >> 3;
			font_y = (pixel_y - 150) >> 3;
			text_color = PAPER;
		end
	end else if (ui_state == S_BOARD) begin
		if (pixel_y >= 70 && pixel_y < 118) begin
			gc = glyph_col(pixel_x, 194, 28, 24, 8);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_BEST_RUN, gc[9:6]); font_x = gc[5:0] >> 2; font_y = (pixel_y - 70) >> 2; text_color = PAPER; end
		end
		if (!glyph_hit && pixel_y >= 366 && pixel_y < 390) begin
			gc = glyph_col(pixel_x, 244, 14, 12, 12);
			if (gc[10]) begin glyph_hit = 1; glyph = text_glyph(TXT_PRESS_START, gc[9:6]); font_x = gc[5:0] >> 1; font_y = (pixel_y - 366) >> 1; text_color = WHITE; end
		end
	end

	if (glyph == G_SPACE)
		glyph_hit = 0;
end

wire [8:0] font_addr = {glyph, font_y};
wire [5:0] font_row;

rom #(
	.DATA_WIDTH(6),
	.ADDR_WIDTH(9),
	.DEPTH(512),
	.INIT_FILE("src/assets/theme_font.mem")
) u_theme_font (
	.clk(clk),
	.addr(font_addr),
	.data(font_row)
);

wire progress_region = pixel_x >= 256 && pixel_x < 576 &&
	pixel_y >= 450 && pixel_y < 468;
wire [2:0] progress_index = pixel_x[9:6] - 3'd4;
wire progress_border = pixel_x[5:0] < 4 || pixel_x[5:0] >= 60 ||
	pixel_y < 452 || pixel_y >= 466;

reg shape_hit;
reg [23:0] shape_color;
integer bar_i;

always @(*) begin
	shape_hit = 0;
	shape_color = PAPER;

	case (ui_state)
		S_TITLE: begin
			shape_hit = 1;
			shape_color = INK;
			if (pixel_y < 16) shape_color = pixel_x[4] ? YELLOW : RED;
			if (pixel_y >= 424) shape_color = pixel_x[5] ^ pixel_y[5] ? PANEL : INK;
			if (pixel_x < 4 || pixel_x >= 636 || pixel_y < 4 || pixel_y >= 476) shape_color = YELLOW;
			if (pixel_x >= 34 && pixel_x < 414 && pixel_y >= 42 && pixel_y < 232) shape_color = RED;
			if (pixel_x >= 24 && pixel_x < 404 && pixel_y >= 32 && pixel_y < 222) shape_color = PANEL;
			if (pixel_x >= 24 && pixel_x < 404 && pixel_y >= 32 && pixel_y < 222 &&
				(pixel_x < 28 || pixel_x >= 400 || pixel_y < 36 || pixel_y >= 218)) shape_color = YELLOW;
			if (pixel_x >= 44 && pixel_x < 204 && pixel_y >= 182 && pixel_y < 218) shape_color = RED;
			if (pixel_x >= 50 && pixel_x < 246 && pixel_y >= 346 && pixel_y < 410) shape_color = INK;
			if (pixel_x >= 44 && pixel_x < 240 && pixel_y >= 340 && pixel_y < 404) shape_color = reward_cursor == 0 ? YELLOW : PANEL;
			if (pixel_x >= 44 && pixel_x < 240 && pixel_y >= 340 && pixel_y < 404 &&
				(pixel_x < 47 || pixel_x >= 237 || pixel_y < 343 || pixel_y >= 401)) shape_color = reward_cursor == 0 ? RED : MUTED;
			if (pixel_x >= 266 && pixel_x < 386 && pixel_y >= 346 && pixel_y < 410) shape_color = INK;
			if (pixel_x >= 260 && pixel_x < 380 && pixel_y >= 340 && pixel_y < 404) shape_color = reward_cursor == 1 ? YELLOW : PANEL;
			if (pixel_x >= 260 && pixel_x < 380 && pixel_y >= 340 && pixel_y < 404 &&
				(pixel_x < 263 || pixel_x >= 377 || pixel_y < 343 || pixel_y >= 401)) shape_color = reward_cursor == 1 ? RED : MUTED;
			if (pixel_x >= 450 && pixel_x < 620 && pixel_y >= 94 && pixel_y < 338) shape_color = RED;
			if (pixel_x >= 440 && pixel_x < 610 && pixel_y >= 84 && pixel_y < 328) shape_color = PANEL;
			if (pixel_x >= 440 && pixel_x < 610 && pixel_y >= 84 && pixel_y < 328 &&
				(pixel_x < 444 || pixel_x >= 606 || pixel_y < 88 || pixel_y >= 324)) shape_color = YELLOW;
			if (pixel_x >= 458 && pixel_x < 592 && pixel_y >= 132 && pixel_y < 286) shape_color = INK;
			if (pixel_x >= 458 && pixel_x < 592 && pixel_y >= 132 && pixel_y < 286 &&
				(pixel_x < 462 || pixel_x >= 588 || pixel_y < 136 || pixel_y >= 282)) shape_color = BLUE;
			if (pixel_x >= 492 && pixel_x < 508 && pixel_y >= 298 && pixel_y < 314) shape_color = YELLOW;
			if (pixel_x >= 522 && pixel_x < 538 && pixel_y >= 298 && pixel_y < 314) shape_color = MINT;
		end

		S_PLAY: begin
			if (pixel_y < 64) begin shape_hit = 1; shape_color = INK; end
			if (pixel_y >= 60 && pixel_y < 64) begin shape_hit = 1; shape_color = YELLOW; end
			if (pixel_y >= 416) begin shape_hit = 1; shape_color = INK; end
			if (pixel_y >= 416 && pixel_y < 420) begin shape_hit = 1; shape_color = YELLOW; end
			if (pixel_y < 60 && (pixel_x == 132 || pixel_x == 302 || pixel_x == 472)) begin shape_hit = 1; shape_color = MUTED; end
			if (pixel_x >= 16 && pixel_x < 624 && pixel_y >= 428 && pixel_y < 442) begin shape_hit = 1; shape_color = MUTED; end
			if (pixel_x >= 19 && pixel_x < 621 && pixel_y >= 431 && pixel_y < 439) begin shape_hit = 1; shape_color = PANEL; end
			for (bar_i = 0; bar_i < 5; bar_i = bar_i + 1) begin
				if (skill_charge > bar_i && pixel_x >= 22 + bar_i * 119 && pixel_x < 132 + bar_i * 119 && pixel_y >= 432 && pixel_y < 438) begin
					shape_hit = 1; shape_color = MINT;
				end
			end
			if (sector != 3 && progress_region) begin
				shape_hit = 1;
				shape_color = combo_chain > progress_index ?
					(combo_chain == 5 ? RED : YELLOW) : PANEL;
				if (progress_border)
					shape_color = MUTED;
			end
			if (sector == 3 && progress_region && progress_index < 3) begin
				shape_hit = 1;
				shape_color = code_step > progress_index ? MINT : PANEL;
				if (progress_border)
					shape_color = MUTED;
			end
			if (pixel_x >= 12 && pixel_x < 104 && pixel_y >= 446 && pixel_y < 474) begin shape_hit = 1; shape_color = skill_on ? YELLOW : RED; end
			if (pixel_x >= 12 && pixel_x < 104 && pixel_y >= 446 && pixel_y < 474 &&
				(pixel_x < 14 || pixel_x >= 102 || pixel_y < 448 || pixel_y >= 472)) begin shape_hit = 1; shape_color = MUTED; end
			if (style_timer != 0 && style_event != 0 &&
				pixel_x >= 250 && pixel_x < 390 && pixel_y >= 70 && pixel_y < 106) begin
				shape_hit = 1; shape_color = INK;
				if (pixel_x < 254 || pixel_x >= 386 || pixel_y < 74 || pixel_y >= 102)
					shape_color = RED;
			end
			if (skill_on && (pixel_x < 8 || pixel_x >= 632 ||
				(pixel_y >= 64 && pixel_y < 72) || (pixel_y >= 408 && pixel_y < 416))) begin
				shape_hit = 1; shape_color = pixel_x[4] ? YELLOW : RED;
			end
			// A fixed 128x32 event plate maps to power-of-two coordinate slices.
			if (style_timer != 0 && pixel_x[9:7] == 3'd2 && pixel_y[8:5] == 3'd4) begin
				shape_hit = 1;
				shape_color = INK;
				if (pixel_x[6:2] == 0 || pixel_x[6:2] == 5'd31 ||
					pixel_y[4:1] == 0 || pixel_y[4:1] == 4'd15)
					shape_color = feedback_color;
			end
			if (style_timer != 0 &&
				pixel_x[9:7] == 3'd2 && pixel_x[6:4] == 3'd3 &&
				pixel_x[3:0] >= 4'd3 && pixel_x[3:0] < 4'd13 &&
				pixel_y[8:5] == 3'd4 && pixel_y[4:0] >= 5'd14 && pixel_y[4:0] < 5'd18) begin
				shape_hit = 1;
				shape_color = feedback_color;
			end
			if (style_timer != 0 && !feedback_negative &&
				pixel_x[9:7] == 3'd2 && pixel_x[6:4] == 3'd3 &&
				pixel_x[3:0] >= 4'd6 && pixel_x[3:0] < 4'd10 &&
				pixel_y[8:5] == 3'd4 && pixel_y[4:0] >= 5'd9 && pixel_y[4:0] < 5'd23) begin
				shape_hit = 1;
				shape_color = feedback_color;
			end
			if (style_timer > 24 && feedback_kind == FEEDBACK_SCORE &&
				feedback_negative && pixel_y >= 64 && pixel_y < 416 &&
				(pixel_x < 6 || pixel_x >= 634)) begin
				shape_hit = 1;
				shape_color = RED;
			end
		end

		S_REWARD: begin
			shape_hit = 1;
			shape_color = INK;
			if (pixel_y < 16) shape_color = pixel_x[4] ? YELLOW : RED;
			if (pixel_x < 4 || pixel_x >= 636 || pixel_y < 4 || pixel_y >= 476) shape_color = YELLOW;
			if (pixel_x >= 122 && pixel_x < 538 && pixel_y >= 146 && pixel_y < 330) shape_color = RED;
			if (pixel_x >= 112 && pixel_x < 528 && pixel_y >= 136 && pixel_y < 320) shape_color = PANEL;
			if (pixel_x >= 112 && pixel_x < 528 && pixel_y >= 136 && pixel_y < 320 &&
				(pixel_x < 116 || pixel_x >= 524 || pixel_y < 140 || pixel_y >= 316)) shape_color = YELLOW;
			for (bar_i = 0; bar_i < 4; bar_i = bar_i + 1) begin
				if (pixel_x >= 190 + bar_i * 68 && pixel_x < 242 + bar_i * 68 &&
					pixel_y >= 344 && pixel_y < 360)
					shape_color = sector > bar_i ? MINT : PANEL;
			end
			if (pixel_x >= 254 && pixel_x < 398 && pixel_y >= 396 && pixel_y < 448) shape_color = RED;
			if (pixel_x >= 248 && pixel_x < 392 && pixel_y >= 390 && pixel_y < 442) shape_color = YELLOW;
			if (pixel_x >= 248 && pixel_x < 392 && pixel_y >= 390 && pixel_y < 442 &&
				(pixel_x < 252 || pixel_x >= 388 || pixel_y < 394 || pixel_y >= 438)) shape_color = PAPER;
		end

		S_RESULT: begin
			shape_hit = 1;
			shape_color = INK;
			if (pixel_x < 4 || pixel_x >= 636 || pixel_y < 4 || pixel_y >= 476) shape_color = YELLOW;
			if (pixel_x >= 36 && pixel_x < 226 && pixel_y >= 44 && pixel_y < 370) shape_color = INK;
			if (pixel_x >= 28 && pixel_x < 218 && pixel_y >= 36 && pixel_y < 362)
				shape_color = score_value >= 200 ? RED : score_value >= 120 ? MINT : score_value >= 70 ? BLUE : score_value >= 30 ? PANEL : RED;
			if (pixel_x >= 28 && pixel_x < 218 && pixel_y >= 36 && pixel_y < 362 &&
				(pixel_x < 32 || pixel_x >= 214 || pixel_y < 40 || pixel_y >= 358)) shape_color = YELLOW;
			if (pixel_x >= 286 && pixel_x < 468 && pixel_y >= 386 && pixel_y < 432) shape_color = INK;
			if (pixel_x >= 280 && pixel_x < 462 && pixel_y >= 380 && pixel_y < 426) shape_color = RED;
			if (pixel_x >= 280 && pixel_x < 462 && pixel_y >= 380 && pixel_y < 426 &&
				(pixel_x < 283 || pixel_x >= 459 || pixel_y < 383 || pixel_y >= 423)) shape_color = YELLOW;
		end

		S_BOARD: begin
			shape_hit = 1;
			shape_color = INK;
			if (pixel_x < 16 && pixel_y < 136) shape_color = RED;
			if (pixel_x < 4 || pixel_x >= 636 || pixel_y < 4 || pixel_y >= 476) shape_color = YELLOW;
			if (pixel_x >= 238 && pixel_x < 426 && pixel_y >= 358 && pixel_y < 404) shape_color = INK;
			if (pixel_x >= 232 && pixel_x < 420 && pixel_y >= 352 && pixel_y < 398) shape_color = RED;
			if (pixel_x >= 232 && pixel_x < 420 && pixel_y >= 352 && pixel_y < 398 &&
				(pixel_x < 235 || pixel_x >= 417 || pixel_y < 355 || pixel_y >= 395)) shape_color = YELLOW;
		end

		default: begin shape_hit = 1; shape_color = INK; end
	endcase
end

reg board_digit_hit;
reg [2:0] board_digit_x;
reg [4:0] board_digit_value;
reg [3:0] board_digit_y;
reg [23:0] board_digit_color;
reg [11:0] board_score_bcd;

always @(*) begin
	board_digit_hit = 0;
	board_digit_x = 0;
	board_digit_value = 0;
	board_digit_y = 0;
	board_digit_color = PAPER;
	board_score_bcd = high_score_bcd;

	case (pixel_y[8:6])
		3'd2: begin board_score_bcd = high_score_bcd; board_digit_color = YELLOW; end
		3'd3: begin board_score_bcd = rank2_bcd; board_digit_color = PAPER; end
		default: begin board_score_bcd = rank3_bcd; board_digit_color = RED; end
	endcase

	if (ui_state == S_PLAY && style_timer != 0 && pixel_x[9:7] == 3'd2 &&
		pixel_y[8:5] == 3'd4 && pixel_y[4:0] >= 5'd4 &&
		pixel_y[4:0] < 5'd28 && pixel_x[3:0] < 4'd12) begin
		board_digit_x = pixel_x[3:1];
		board_digit_y = (pixel_y[4:0] - 5'd4) >> 1;
		board_digit_color = feedback_color;
		case (pixel_x[6:4])
			3'd2: if (feedback_kind != FEEDBACK_SCORE) begin
				board_digit_hit = 1;
				board_digit_value = feedback_kind == FEEDBACK_TIME ? G_T : G_E;
			end
			3'd4: begin
				board_digit_hit = 1;
				board_digit_value = {1'b0, feedback_bcd[7:4]};
			end
			3'd5: begin
				board_digit_hit = 1;
				board_digit_value = {1'b0, feedback_bcd[3:0]};
			end
			default: begin end
		endcase
	end else if (ui_state == S_BOARD && pixel_y[8:6] >= 3'd2 && pixel_y[8:6] <= 3'd4 &&
		pixel_y[5:0] >= 6'd8 && pixel_y[5:0] < 6'd56) begin
		board_digit_y = (pixel_y[5:0] - 6'd8) >> 2;
		if (pixel_x >= 192 && pixel_x < 216) begin
			board_digit_hit = 1;
			board_digit_x = pixel_x[4:2];
			board_digit_value = pixel_y[8:6] - 3'd1;
		end else if (pixel_x >= 256 && pixel_x < 352 && pixel_x[4:0] < 5'd24) begin
			board_digit_hit = 1;
			board_digit_x = pixel_x[4:2];
			case (pixel_x[6:5])
				0: board_digit_value = board_score_bcd[11:8];
				1: board_digit_value = board_score_bcd[7:4];
				default: board_digit_value = board_score_bcd[3:0];
			endcase
		end
	end
end

wire [8:0] board_digit_addr = {board_digit_value, board_digit_y};
wire [5:0] board_digit_row;

rom #(
	.DATA_WIDTH(6),
	.ADDR_WIDTH(9),
	.DEPTH(512),
	.INIT_FILE("src/assets/theme_font.mem")
) u_board_digits (
	.clk(clk),
	.addr(board_digit_addr),
	.data(board_digit_row)
);

wire title_player_hit = ui_state == S_TITLE && pixel_x >= 462 && pixel_x < 590 && pixel_y >= 144 && pixel_y < 272;
wire [6:0] title_player_x = pixel_x - 462;
wire [6:0] title_player_y = pixel_y - 144;
wire [9:0] title_player_addr = {title_player_y[6:2], title_player_x[6:2]};
wire [15:0] title_player_rgb565;

rom #(
	.DATA_WIDTH(16),
	.ADDR_WIDTH(10),
	.DEPTH(1024),
	.INIT_FILE("src/assets/player_arcade_idle_32.mem")
) u_title_player (
	.clk(clk),
	.addr(title_player_addr),
	.data(title_player_rgb565)
);

function [23:0] rgb565_to_bgr888;
	input [15:0] rgb565;
	reg [7:0] r;
	reg [7:0] g;
	reg [7:0] b;
	begin
		r = {rgb565[15:11], rgb565[15:13]};
		g = {rgb565[10:5], rgb565[10:9]};
		b = {rgb565[4:0], rgb565[4:2]};
		rgb565_to_bgr888 = {b, g, r};
	end
endfunction

reg glyph_hit_d;
reg [2:0] font_x_d;
reg [23:0] text_color_d;
reg shape_hit_d;
reg [23:0] shape_color_d;
reg board_digit_hit_d;
reg [2:0] board_digit_x_d;
reg [23:0] board_digit_color_d;
reg title_player_hit_d;
reg [SVO_BITS_PER_PIXEL-1:0] base_d;
reg [0:0] tuser_d;
reg tvalid_d;

assign in_axis_tready = out_axis_tready;
assign out_axis_tvalid = tvalid_d;
assign out_axis_tuser = tuser_d;

wire glyph_on = glyph_hit_d && font_row[3'd5 - font_x_d];
wire board_digit_on = board_digit_hit_d && board_digit_row[3'd5 - board_digit_x_d];
wire title_player_on = title_player_hit_d && title_player_rgb565 != 16'h0000;

assign out_axis_tdata =
	glyph_on ? text_color_d :
	board_digit_on ? board_digit_color_d :
	title_player_on ? rgb565_to_bgr888(title_player_rgb565) :
	shape_hit_d ? shape_color_d :
	base_d;

always @(posedge clk) begin
	if (!resetn) begin
		glyph_hit_d <= 0;
		font_x_d <= 0;
		text_color_d <= INK;
		shape_hit_d <= 0;
		shape_color_d <= PAPER;
		board_digit_hit_d <= 0;
		board_digit_x_d <= 0;
		board_digit_color_d <= PAPER;
		title_player_hit_d <= 0;
		base_d <= 0;
		tuser_d <= 0;
		tvalid_d <= 0;
	end else if (out_axis_tready) begin
		tvalid_d <= in_axis_tvalid;
		if (fire) begin
			glyph_hit_d <= glyph_hit;
			font_x_d <= font_x;
			text_color_d <= text_color;
			shape_hit_d <= shape_hit;
			shape_color_d <= shape_color;
			board_digit_hit_d <= board_digit_hit;
			board_digit_x_d <= board_digit_x;
			board_digit_color_d <= board_digit_color;
			title_player_hit_d <= title_player_hit;
			base_d <= in_axis_tdata;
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
				vcursor <= vcursor + 1;
		end else begin
			hcursor <= hcursor + 1;
		end
	end
end

endmodule
