`timescale 1ns / 1ps

module air_input_mapper_tb;
reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg btn_left = 0;
reg btn_right = 0;
reg btn_action = 0;
wire left;
wire right;
wire up;
wire down;
wire fire;

always #5 clk = ~clk;

air_input_mapper #(
	.SOLO_DELAY_FRAMES(3)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left_pressed(btn_left),
	.btn_right_pressed(btn_right),
	.btn_action_pressed(btn_action),
	.move_left(left),
	.move_right(right),
	.move_up(up),
	.move_down(down),
	.fire(fire)
);

task pulse_frame;
	begin
		@(negedge clk); frame_tick = 1;
		@(negedge clk); frame_tick = 0;
		repeat (2) @(negedge clk);
	end
endtask

task expect_outputs;
	input [4:0] expected;
	begin
		#1;
		if ({fire, down, up, right, left} !== expected)
			$fatal(1, "three-button mapper mismatch buttons=%b outputs=%b expected=%b",
				{btn_action, btn_right, btn_left},
				{fire, down, up, right, left},
				expected);
	end
endtask

initial begin
	repeat (2) @(negedge clk);
	resetn = 1;
	expect_outputs(5'b00000);

	btn_left = 1;
	expect_outputs(5'b00001);
	btn_left = 0;
	btn_right = 1;
	expect_outputs(5'b00010);

	btn_right = 0;
	btn_left = 1;
	btn_action = 1;
	expect_outputs(5'b00100);
	pulse_frame();
	expect_outputs(5'b00100);

	btn_left = 0;
	btn_right = 1;
	expect_outputs(5'b01000);
	pulse_frame();
	expect_outputs(5'b01000);

	btn_right = 0;
	expect_outputs(5'b00000);
	pulse_frame();
	expect_outputs(5'b00000);
	pulse_frame();
	// The level becomes ready between the second and third sampling edge;
	// the game controller consumes it on the third frame.
	expect_outputs(5'b10000);
	pulse_frame();
	expect_outputs(5'b10000);

	btn_action = 0;
	pulse_frame();
	expect_outputs(5'b00000);

	btn_left = 1;
	btn_right = 1;
	expect_outputs(5'b00000);
	btn_action = 1;
	expect_outputs(5'b00000);
	repeat (4) pulse_frame();
	expect_outputs(5'b00000);

	btn_left = 0;
	btn_right = 0;
	// An ambiguous all-button chord must re-arm ACTION; it cannot inherit
	// the earlier solo counter and fire immediately.
	expect_outputs(5'b00000);
	pulse_frame();
	expect_outputs(5'b00000);
	pulse_frame();
	expect_outputs(5'b10000);

	$display("PASS: three physical buttons map levels/chords to four-way movement and delayed ACTION");
	$finish;
end
endmodule
