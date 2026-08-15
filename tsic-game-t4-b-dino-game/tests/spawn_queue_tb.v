`timescale 1ns / 1ps

module spawn_queue_tb;
reg clk = 1'b0;
reg resetn = 1'b0;
reg enable = 1'b0;
wire pop;
wire [10:0] spawn_data;
wire empty;
wire full;
wire [2:0] level;

integer samples;
integer cycles;
integer lane_count [0:6];
integer type_count [0:6];
integer i;

always #5 clk = ~clk;
assign pop = !empty;

spawn_queue #(
	.FIFO_DEPTH(4),
	.FIFO_ADDR_W(2),
	.POS_SEED(32'hD10D_2026),
	.TYPE_SEED(32'h4B00_CAFE)
) dut (
	.clk(clk),
	.resetn(resetn),
	.enable(enable),
	.pop(pop),
	.spawn_data(spawn_data),
	.empty(empty),
	.full(full),
	.level(level)
);

initial begin
	for (i = 0; i < 7; i = i + 1) begin
		lane_count[i] = 0;
		type_count[i] = 0;
	end
	samples = 0;
	cycles = 0;

	repeat (3) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;
	enable = 1'b1;

	while (samples < 700 && cycles < 4000) begin
		@(negedge clk);
		cycles = cycles + 1;
		if (!empty) begin
			if (spawn_data[9:7] > 3'd6)
				$fatal(1, "FAIL: invalid lane %0d", spawn_data[9:7]);
			if (spawn_data[2:0] > 3'd6)
				$fatal(1, "FAIL: invalid type %0d", spawn_data[2:0]);
			lane_count[spawn_data[9:7]] = lane_count[spawn_data[9:7]] + 1;
			type_count[spawn_data[2:0]] = type_count[spawn_data[2:0]] + 1;
			samples = samples + 1;
		end
	end

	if (samples != 700)
		$fatal(1, "FAIL: only received %0d accepted candidates", samples);
	for (i = 0; i < 7; i = i + 1) begin
		if (lane_count[i] == 0)
			$fatal(1, "FAIL: lane %0d never appeared", i);
		if (type_count[i] == 0)
			$fatal(1, "FAIL: type %0d never appeared", i);
	end

	$display("PASS: spawn_queue_tb (700 accepted candidates, lanes 0..6 only)");
	$finish;
end

initial begin
	#100000;
	$fatal(1, "FAIL: spawn_queue_tb timeout");
end
endmodule
