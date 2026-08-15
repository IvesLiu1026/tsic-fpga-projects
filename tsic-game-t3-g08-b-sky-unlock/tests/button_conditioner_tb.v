`timescale 1ns / 1ps

module button_conditioner_tb;
reg clk = 0;
reg resetn = 0;
reg raw_n = 1;
wire pressed;

always #5 clk = ~clk;

button_conditioner #(
	.DEBOUNCE_CYCLES(3)
) dut (
	.clk(clk),
	.resetn(resetn),
	.raw_n(raw_n),
	.pressed(pressed)
);

task cycles;
	input integer count;
	integer i;
	begin
		for (i = 0; i < count; i = i + 1)
			@(posedge clk);
		#1;
	end
endtask

initial begin
	cycles(3);
	resetn = 1;
	cycles(5);
	if (pressed !== 0)
		$fatal(1, "released active-low button must read as not pressed");

	// A one-cycle electrical bounce must not become a game input.
	raw_n = 0;
	cycles(1);
	raw_n = 1;
	cycles(5);
	if (pressed !== 0)
		$fatal(1, "short bounce incorrectly became a press");

	// The two synchronizer stages plus debounce delay are intentional.
	raw_n = 0;
	cycles(6);
	if (pressed !== 1)
		$fatal(1, "stable active-low press was not accepted");

	raw_n = 1;
	cycles(6);
	if (pressed !== 0)
		$fatal(1, "stable release was not accepted");

	$display("PASS: active-low button synchronization and debounce");
	$finish;
end
endmodule
