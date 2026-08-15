`timescale 1ns / 1ps

module debounce_bank_tb;
reg clk = 0;
reg resetn = 0;
reg [2:0] in_n = 3'b111;
wire [2:0] pressed;

always #5 clk = ~clk;

debounce_bank #(
	.WIDTH(3),
	.SAMPLE_CYCLES(2),
	.CNT_BITS(1)
) dut (
	.clk(clk),
	.resetn(resetn),
	.in_n(in_n),
	.pressed(pressed)
);

task sample_tick;
	begin
		repeat (2) @(negedge clk);
	end
endtask

initial begin
	repeat (2) @(negedge clk);
	resetn = 1;
	sample_tick();
	if (pressed !== 3'b000)
		$fatal(1, "released inputs must remain inactive");

	// A one-sample glitch is rejected.
	in_n[1] = 0;
	sample_tick();
	in_n[1] = 1;
	sample_tick();
	if (pressed[1])
		$fatal(1, "one-sample press bounce must be rejected");

	// Two matching samples accept the press and release.
	in_n[1] = 0;
	sample_tick();
	sample_tick();
	if (!pressed[1])
		$fatal(1, "stable active-low press must become active-high");
	in_n[1] = 1;
	sample_tick();
	sample_tick();
	if (pressed[1])
		$fatal(1, "stable release must clear the pressed level");

	$display("PASS: shared debounce bank rejects bounce and preserves button order");
	$finish;
end
endmodule
