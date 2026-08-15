`timescale 1ns / 1ps

// The production board has only the original right-side three buttons:
//
//   LEFT                       move left
//   RIGHT                      move right
//   ACTION                     fire / restart after GAME OVER
//   LEFT  + ACTION             move up
//   RIGHT + ACTION             move down
//
// Opposing or three-button combinations are deliberately neutral.  ACTION
// must remain solo for SOLO_DELAY_FRAMES before fire becomes active.  This
// frame-domain grace period prevents an intended vertical chord from firing
// once while the two mechanical buttons finish debouncing at different times.
module air_input_mapper #(
	parameter [2:0] SOLO_DELAY_FRAMES = 3'd3
) (
	input wire clk,
	input wire resetn,
	input wire frame_tick,
	input wire btn_left_pressed,
	input wire btn_right_pressed,
	input wire btn_action_pressed,
	output wire move_left,
	output wire move_right,
	output wire move_up,
	output wire move_down,
	output wire fire
);

localparam [2:0] SOLO_READY_COUNT = SOLO_DELAY_FRAMES - 3'd1;

reg [2:0] solo_frames;

wire left_only =
	btn_left_pressed && !btn_right_pressed && !btn_action_pressed;
wire right_only =
	btn_right_pressed && !btn_left_pressed && !btn_action_pressed;
wire up_chord =
	btn_left_pressed && !btn_right_pressed && btn_action_pressed;
wire down_chord =
	btn_right_pressed && !btn_left_pressed && btn_action_pressed;
wire action_solo =
	btn_action_pressed && !btn_left_pressed && !btn_right_pressed;

assign move_left = left_only;
assign move_right = right_only;
assign move_up = up_chord;
assign move_down = down_chord;
assign fire = action_solo && (solo_frames >= SOLO_READY_COUNT);

always @(posedge clk) begin
	if (!resetn) begin
		solo_frames <= 0;
	end else if (frame_tick) begin
		if (!action_solo) begin
			solo_frames <= 0;
		end else if (solo_frames < SOLO_DELAY_FRAMES) begin
			solo_frames <= solo_frames + 1'b1;
		end
	end
end

endmodule
