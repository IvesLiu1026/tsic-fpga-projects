`timescale 1ns / 1ps

module reset_sync_tb;
reg clk = 0;
reg ext_reset = 0;
wire resetn;

always #5 clk = ~clk;

reset_sync dut (
	.clk(clk),
	.ext_reset(ext_reset),
	.resetn(resetn)
);

initial begin
	#2;
	if (resetn !== 0)
		$fatal(1, "reset must begin asserted");

	@(negedge clk); ext_reset = 1;
	repeat (3) begin
		@(posedge clk); #1;
		if (resetn !== 0)
			$fatal(1, "reset release must wait for four destination clocks");
	end
	@(posedge clk); #1;
	if (resetn !== 1)
		$fatal(1, "reset must release from the fourth synchronizer stage");

	#2 ext_reset = 0;
	#1;
	if (resetn !== 0)
		$fatal(1, "external reset assertion must be asynchronous");

	$display("PASS: asynchronous reset assertion and synchronized release");
	$finish;
end
endmodule
