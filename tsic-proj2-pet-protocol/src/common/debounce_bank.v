`timescale 1ns / 1ps

// One sampling counter debounces a bank of active-low buttons. A level must be
// observed on two consecutive sample ticks before it becomes visible.
module debounce_bank #(
	parameter WIDTH = 6,
	parameter SAMPLE_CYCLES = 50000,
	parameter CNT_BITS = $clog2(SAMPLE_CYCLES)
) (
	input clk,
	input resetn,
	input [WIDTH-1:0] in_n,
	output reg [WIDTH-1:0] pressed
);

reg [CNT_BITS-1:0] sample_count;
reg [WIDTH-1:0] previous_sample;
wire [WIDTH-1:0] active_sample = ~in_n;
integer i;

always @(posedge clk) begin
	if (!resetn) begin
		sample_count <= 0;
		previous_sample <= 0;
		pressed <= 0;
	end else if (sample_count == SAMPLE_CYCLES - 1) begin
		sample_count <= 0;
		for (i = 0; i < WIDTH; i = i + 1) begin
			if (active_sample[i] == previous_sample[i])
				pressed[i] <= active_sample[i];
		end
		previous_sample <= active_sample;
	end else begin
		sample_count <= sample_count + 1'b1;
	end
end

endmodule
