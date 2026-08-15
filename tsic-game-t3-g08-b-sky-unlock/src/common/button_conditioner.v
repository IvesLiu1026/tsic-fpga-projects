`timescale 1ns / 1ps

module button_conditioner #(
	parameter DEBOUNCE_CYCLES = 200000
) (
	input wire clk,
	input wire resetn,
	input wire raw_n,
	output wire pressed
);
wire raw_sync;

ff_sync u_sync (
	.clk(clk),
	.resetn(resetn),
	.in(raw_n),
	.out(raw_sync)
);

debounce #(
	.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
) u_debounce (
	.clk(clk),
	.resetn(resetn),
	.in(raw_sync),
	.out(pressed)
);

endmodule
