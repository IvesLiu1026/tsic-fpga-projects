`timescale 1ns / 1ps

module button_check_video (
	input clk,
	input resetn,
	input [4:0] button_live,
	input [4:0] button_seen,
	output reg out_axis_tvalid,
	input out_axis_tready,
	output reg [23:0] out_axis_tdata,
	output reg [0:0] out_axis_tuser
);

localparam [23:0] INK    = 24'h151114;
localparam [23:0] PANEL  = 24'h31242C;
localparam [23:0] MUTED  = 24'h6A5B62;
localparam [23:0] PAPER  = 24'hD7E4E7;
localparam [23:0] RED    = 24'h3C3C69;
localparam [23:0] YELLOW = 24'h4FA8D4;
localparam [23:0] MINT   = 24'h789B6F;
localparam [23:0] BLUE   = 24'h9C754E;

reg [9:0] hcursor;
reg [8:0] vcursor;
reg [23:0] scene_color;
reg card_valid;
reg [2:0] card_index;
reg [9:0] card_x0;
reg [6:0] slot_digit;
reg [6:0] first_digit;
reg [6:0] second_digit;
reg [6:0] local_x;
reg [6:0] local_y;
reg [5:0] digit_x;
reg [5:0] digit_y;

wire all_seen = &button_seen;

// Segment order is a, b, c, d, e, f, g.
function seven_segment_pixel;
	input [6:0] segments;
	input [5:0] x;
	input [5:0] y;
	begin
		seven_segment_pixel =
			(segments[6] && y < 4 && x >= 4 && x < 17) ||
			(segments[5] && x >= 16 && y >= 4 && y < 20) ||
			(segments[4] && x >= 16 && y >= 20 && y < 36) ||
			(segments[3] && y >= 36 && x >= 4 && x < 17) ||
			(segments[2] && x < 4 && y >= 20 && y < 36) ||
			(segments[1] && x < 4 && y >= 4 && y < 20) ||
			(segments[0] && y >= 18 && y < 22 && x >= 4 && x < 17);
	end
endfunction

always @(*) begin
	card_valid = 1;
	card_index = 0;
	card_x0 = 20;
	if (hcursor >= 20 && hcursor < 124) begin card_index = 0; card_x0 = 20; end
	else if (hcursor >= 144 && hcursor < 248) begin card_index = 1; card_x0 = 144; end
	else if (hcursor >= 268 && hcursor < 372) begin card_index = 2; card_x0 = 268; end
	else if (hcursor >= 392 && hcursor < 496) begin card_index = 3; card_x0 = 392; end
	else if (hcursor >= 516 && hcursor < 620) begin card_index = 4; card_x0 = 516; end
	else card_valid = 0;

	case (card_index)
		0: begin slot_digit = 7'b0110000; first_digit = 7'b0110000; second_digit = 7'b1111011; end // 1 / 19
		1: begin slot_digit = 7'b1101101; first_digit = 7'b0110000; second_digit = 7'b1011111; end // 2 / 16
		2: begin slot_digit = 7'b1111001; first_digit = 7'b0110000; second_digit = 7'b1111001; end // 3 / 13
		3: begin slot_digit = 7'b0110011; first_digit = 7'b0110000; second_digit = 7'b1110000; end // 4 / 17
		default: begin slot_digit = 7'b1011011; first_digit = 7'b0110000; second_digit = 7'b1111111; end // 5 / 18
	endcase

	local_x = hcursor - card_x0;
	local_y = vcursor - 9'd128;
	digit_x = 0;
	digit_y = vcursor - 9'd310;

	scene_color = vcursor[2:0] == 0 ? 24'h1C1417 : INK;

	// Five lamps make the test order obvious even before a button is pressed.
	if (vcursor >= 24 && vcursor < 64) begin
		if (hcursor >= 170 && hcursor < 214) scene_color = button_seen[0] ? MINT : RED;
		else if (hcursor >= 234 && hcursor < 278) scene_color = button_seen[1] ? MINT : RED;
		else if (hcursor >= 298 && hcursor < 342) scene_color = button_seen[2] ? MINT : RED;
		else if (hcursor >= 362 && hcursor < 406) scene_color = button_seen[3] ? MINT : RED;
		else if (hcursor >= 426 && hcursor < 470) scene_color = button_seen[4] ? MINT : RED;
	end

	if (hcursor < 5 || hcursor >= 635 || vcursor < 5 || vcursor >= 475)
		scene_color = all_seen ? MINT : YELLOW;
	if (vcursor >= 78 && vcursor < 84)
		scene_color = all_seen ? MINT : RED;

	if (card_valid && vcursor >= 104 && vcursor < 382) begin
		scene_color = PANEL;
		if (hcursor < card_x0 + 4 || hcursor >= card_x0 + 100 ||
			vcursor < 108 || vcursor >= 378)
			scene_color = button_seen[card_index] ? MINT : MUTED;

		if (vcursor >= 128 && vcursor < 168 &&
			hcursor >= card_x0 + 42 && hcursor < card_x0 + 62 &&
			seven_segment_pixel(slot_digit, local_x - 42, local_y))
			scene_color = PAPER;

		if (hcursor >= card_x0 + 16 && hcursor < card_x0 + 88 &&
			vcursor >= 188 && vcursor < 268) begin
			if (hcursor < card_x0 + 21 || hcursor >= card_x0 + 83 ||
				vcursor < 193 || vcursor >= 263)
				scene_color = PAPER;
			else if (button_live[card_index])
				scene_color = YELLOW;
			else if (button_seen[card_index])
				scene_color = MINT;
			else
				scene_color = RED;
		end

		if (vcursor >= 282 && vcursor < 290 &&
			hcursor >= card_x0 + 16 && hcursor < card_x0 + 88)
			scene_color = button_live[card_index] ? PAPER : INK;

		// FPGA physical pin numbers in left-to-right button order.
		if (vcursor >= 310 && vcursor < 350) begin
			if (hcursor >= card_x0 + 29 && hcursor < card_x0 + 49) begin
				digit_x = hcursor - card_x0 - 29;
				if (seven_segment_pixel(first_digit, digit_x, digit_y))
					scene_color = button_seen[card_index] ? MINT : PAPER;
			end
			if (hcursor >= card_x0 + 55 && hcursor < card_x0 + 75) begin
				digit_x = hcursor - card_x0 - 55;
				if (seven_segment_pixel(second_digit, digit_x, digit_y))
					scene_color = button_seen[card_index] ? MINT : PAPER;
			end
		end
	end

	if (vcursor >= 420 && vcursor < 448 && hcursor >= 70 && hcursor < 570) begin
		if (all_seen)
			scene_color = MINT;
		else if (vcursor >= 428 && vcursor < 440) begin
			if (hcursor >= 90 && hcursor < 166) scene_color = button_seen[0] ? MINT : RED;
			else if (hcursor >= 188 && hcursor < 264) scene_color = button_seen[1] ? MINT : RED;
			else if (hcursor >= 286 && hcursor < 362) scene_color = button_seen[2] ? MINT : RED;
			else if (hcursor >= 384 && hcursor < 460) scene_color = button_seen[3] ? MINT : RED;
			else if (hcursor >= 482 && hcursor < 558) scene_color = button_seen[4] ? MINT : RED;
			else scene_color = BLUE;
		end else
			scene_color = BLUE;
	end
end

always @(posedge clk) begin
	if (!resetn) begin
		hcursor <= 0;
		vcursor <= 0;
		out_axis_tvalid <= 0;
		out_axis_tdata <= 0;
		out_axis_tuser <= 0;
	end else if (!out_axis_tvalid || out_axis_tready) begin
		out_axis_tvalid <= 1;
		out_axis_tdata <= scene_color;
		out_axis_tuser[0] <= hcursor == 0 && vcursor == 0;
		if (hcursor == 639) begin
			hcursor <= 0;
			if (vcursor == 479)
				vcursor <= 0;
			else
				vcursor <= vcursor + 1'b1;
		end else begin
			hcursor <= hcursor + 1'b1;
		end
	end
end

endmodule
