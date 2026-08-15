`timescale 1ns / 1ps
`include "game/dino_defs.vh"

// Menu-local state only.  The main game controller remains the sole owner of
// the application state machine; this module owns cursor/skin selection and
// emits one-cycle requests.
module dino_menu (
	input clk,
	input resetn,
	input [2:0] game_state,
	input btn_left,
	input btn_right,
	input btn_enter,
	input btn_back,

	output reg menu_cursor,
	output reg [1:0] selected_skin,
	output reg play_request,
	output reg skin_request,
	output reg skin_done,
	output reg skin_cancel
);
reg btn_left_q;
reg btn_right_q;
reg btn_enter_q;
reg btn_back_q;

wire left_rise = btn_left && !btn_left_q;
wire right_rise = btn_right && !btn_right_q;
wire enter_rise = btn_enter && !btn_enter_q;
wire back_rise = btn_back && !btn_back_q;

always @(posedge clk) begin
	if (!resetn) begin
		btn_left_q <= 1'b0;
		btn_right_q <= 1'b0;
		btn_enter_q <= 1'b0;
		btn_back_q <= 1'b0;
		menu_cursor <= 1'b0;
		selected_skin <= 2'd0;
		play_request <= 1'b0;
		skin_request <= 1'b0;
		skin_done <= 1'b0;
		skin_cancel <= 1'b0;
	end else begin
		btn_left_q <= btn_left;
		btn_right_q <= btn_right;
		btn_enter_q <= btn_enter;
		btn_back_q <= btn_back;
		play_request <= 1'b0;
		skin_request <= 1'b0;
		skin_done <= 1'b0;
		skin_cancel <= 1'b0;

		case (game_state)
			`DINO_STATE_TITLE: begin
				if (left_rise ^ right_rise)
					menu_cursor <= ~menu_cursor;
				if (enter_rise) begin
					if (menu_cursor)
						skin_request <= 1'b1;
					else
						play_request <= 1'b1;
				end
			end

			`DINO_STATE_SKIN: begin
				if (left_rise && !right_rise)
					selected_skin <= selected_skin - 2'd1;
				else if (right_rise && !left_rise)
					selected_skin <= selected_skin + 2'd1;

				if (enter_rise)
					skin_done <= 1'b1;
				else if (back_rise)
					skin_cancel <= 1'b1;
			end

			default: begin
				menu_cursor <= menu_cursor;
				selected_skin <= selected_skin;
			end
		endcase
	end
end
endmodule
