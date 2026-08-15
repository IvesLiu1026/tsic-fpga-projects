`timescale 1ns / 1ps
`include "game/dino_defs.vh"

module dino_menu_tb;
reg clk = 1'b0;
reg resetn = 1'b0;
reg [2:0] game_state = `DINO_STATE_TITLE;
reg btn_left = 1'b0;
reg btn_right = 1'b0;
reg btn_enter = 1'b0;
reg btn_back = 1'b0;

wire menu_cursor;
wire [1:0] selected_skin;
wire play_request;
wire skin_request;
wire skin_done;
wire skin_cancel;

always #5 clk = ~clk;

dino_menu dut (
	.clk(clk),
	.resetn(resetn),
	.game_state(game_state),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_enter(btn_enter),
	.btn_back(btn_back),
	.menu_cursor(menu_cursor),
	.selected_skin(selected_skin),
	.play_request(play_request),
	.skin_request(skin_request),
	.skin_done(skin_done),
	.skin_cancel(skin_cancel)
);

task drive_buttons;
	input left;
	input right;
	input enter;
	input back;
	begin
		@(negedge clk);
		btn_left = left;
		btn_right = right;
		btn_enter = enter;
		btn_back = back;
		@(posedge clk);
		#1;
	end
endtask

task release_buttons;
	begin
		drive_buttons(1'b0, 1'b0, 1'b0, 1'b0);
	end
endtask

task expect1;
	input actual;
	input expected;
	input [8*80-1:0] label;
	begin
		if (actual !== expected) begin
			$display("FAIL: %0s expected %0b, got %0b", label, expected, actual);
			$fatal(1);
		end
	end
endtask

task expect2;
	input [1:0] actual;
	input [1:0] expected;
	input [8*80-1:0] label;
	begin
		if (actual !== expected) begin
			$display("FAIL: %0s expected %0d, got %0d", label, expected, actual);
			$fatal(1);
		end
	end
endtask

task tap_skin_right;
	input [1:0] expected_skin;
	begin
		drive_buttons(1'b0, 1'b1, 1'b0, 1'b0);
		expect2(selected_skin, expected_skin, "right cycles selected skin");
		release_buttons();
	end
endtask

initial begin
	repeat (3) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;
	@(posedge clk);
	#1;

	expect1(menu_cursor, 1'b0, "reset cursor selects PLAY");
	expect2(selected_skin, 2'd0, "reset skin is zero");
	expect1(play_request, 1'b0, "reset play request");
	expect1(skin_request, 1'b0, "reset skin request");

	// A held direction produces one menu edge, not auto-repeat.
	drive_buttons(1'b1, 1'b0, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b1, "left edge selects CHANGE SKIN");
	drive_buttons(1'b1, 1'b0, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b1, "held left does not repeat");
	drive_buttons(1'b1, 1'b0, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b1, "continued held left does not repeat");
	release_buttons();

	// Either direction toggles the two-choice title cursor.
	drive_buttons(1'b0, 1'b1, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b0, "right edge returns to PLAY");
	release_buttons();

	// Simultaneous directions are explicitly neutral.
	drive_buttons(1'b1, 1'b1, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b0, "simultaneous title directions are neutral");
	drive_buttons(1'b1, 1'b1, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b0, "held simultaneous directions stay neutral");
	release_buttons();

	// PLAY emits exactly one cycle even if ENTER remains held.
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(play_request, 1'b1, "PLAY enter emits request");
	expect1(skin_request, 1'b0, "PLAY does not emit skin request");
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(play_request, 1'b0, "held enter emits one PLAY request");
	release_buttons();

	// Enter the skin menu from the second title option.
	drive_buttons(1'b0, 1'b1, 1'b0, 1'b0);
	expect1(menu_cursor, 1'b1, "cursor selects CHANGE SKIN");
	release_buttons();
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(skin_request, 1'b1, "CHANGE SKIN enter emits request");
	expect1(play_request, 1'b0, "CHANGE SKIN does not emit play request");
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(skin_request, 1'b0, "held enter emits one skin request");
	release_buttons();

	game_state = `DINO_STATE_SKIN;

	// Four 2-bit skin IDs wrap in both directions.
	drive_buttons(1'b1, 1'b0, 1'b0, 1'b0);
	expect2(selected_skin, 2'd3, "left wraps skin 0 to 3");
	drive_buttons(1'b1, 1'b0, 1'b0, 1'b0);
	expect2(selected_skin, 2'd3, "held skin left does not repeat");
	release_buttons();

	drive_buttons(1'b1, 1'b1, 1'b0, 1'b0);
	expect2(selected_skin, 2'd3, "simultaneous skin directions are neutral");
	release_buttons();

	tap_skin_right(2'd0);
	tap_skin_right(2'd1);
	tap_skin_right(2'd2);
	tap_skin_right(2'd3);
	tap_skin_right(2'd0);

	// ENTER confirms and BACK cancels; each request is a one-cycle pulse.
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(skin_done, 1'b1, "skin enter confirms");
	expect1(skin_cancel, 1'b0, "skin confirm is not cancel");
	drive_buttons(1'b0, 1'b0, 1'b1, 1'b0);
	expect1(skin_done, 1'b0, "held confirm emits one pulse");
	release_buttons();

	drive_buttons(1'b0, 1'b0, 1'b0, 1'b1);
	expect1(skin_cancel, 1'b1, "skin back cancels");
	expect1(skin_done, 1'b0, "skin cancel is not confirm");
	drive_buttons(1'b0, 1'b0, 1'b0, 1'b1);
	expect1(skin_cancel, 1'b0, "held cancel emits one pulse");
	release_buttons();

	$display("PASS: dino_menu_tb");
	$finish;
end

initial begin
	#20000;
	$fatal(1, "FAIL: dino_menu_tb timeout");
end
endmodule
