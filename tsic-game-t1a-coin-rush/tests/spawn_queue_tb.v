`timescale 1ns / 1ps

module spawn_queue_tb;
localparam integer TARGET_SAMPLES = 512;

reg clk = 1'b0;
reg resetn = 1'b0;
reg enable = 1'b0;
reg pop = 1'b0;

wire [10:0] spawn_data;
wire empty;
wire full;
wire [2:0] level;

integer samples = 0;
integer cycles = 0;
integer coin_count = 0;
integer bomb_count = 0;
integer star_count = 0;
integer type0_count = 0;
integer type1_count = 0;
integer type2_count = 0;
integer type3_count = 0;
integer type4_count = 0;
integer type7_count = 0;

always #5 clk = ~clk;

spawn_queue #(
	.FIFO_DEPTH(4),
	.FIFO_ADDR_W(2),
	.POS_SEED(32'hACE1_1234),
	.TYPE_SEED(32'h1D2C_3B4A)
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

task fail_type;
	input [2:0] bad_type;
	begin
		$display("FAIL: spawn_queue emitted forbidden type %0d at sample %0d",
			bad_type, samples);
		$fatal(1);
	end
endtask

initial begin
	repeat (3) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;
	enable = 1'b1;

	// Sample the FIFO head immediately before the following rising edge pops it.
	// This continuously drains/refills the queue and covers hundreds of PRNG
	// outputs instead of inspecting only its initial four entries.
	while (samples < TARGET_SAMPLES && cycles < 5000) begin
		@(negedge clk);
		cycles = cycles + 1;
		if (!empty) begin
			case (spawn_data[2:0])
				3'd0: begin
					type0_count = type0_count + 1;
					coin_count = coin_count + 1;
				end
				3'd1: begin
					type1_count = type1_count + 1;
					coin_count = coin_count + 1;
				end
				3'd2: begin
					type2_count = type2_count + 1;
					coin_count = coin_count + 1;
				end
				3'd3: begin
					type3_count = type3_count + 1;
					bomb_count = bomb_count + 1;
				end
				3'd4: begin
					type4_count = type4_count + 1;
					bomb_count = bomb_count + 1;
				end
				3'd7: begin
					type7_count = type7_count + 1;
					star_count = star_count + 1;
				end
				default: fail_type(spawn_data[2:0]);
			endcase
			samples = samples + 1;
			pop = 1'b1;
		end else begin
			pop = 1'b0;
		end
	end

	if (samples != TARGET_SAMPLES) begin
		$display("FAIL: only collected %0d of %0d requested samples",
			samples, TARGET_SAMPLES);
		$fatal(1);
	end
	if (coin_count == 0 || bomb_count == 0 || star_count == 0) begin
		$display("FAIL: missing category: coins=%0d bombs=%0d stars=%0d",
			coin_count, bomb_count, star_count);
		$fatal(1);
	end

	$display("PASS: spawn_queue_tb (%0d samples)", samples);
	$display("      types 0/1/2/3/4/7 = %0d/%0d/%0d/%0d/%0d/%0d",
		type0_count, type1_count, type2_count,
		type3_count, type4_count, type7_count);
	$display("      categories coin/bomb/star = %0d/%0d/%0d",
		coin_count, bomb_count, star_count);
	$finish;
end

initial begin
	#200000;
	$display("FAIL: spawn_queue_tb timeout");
	$fatal(1);
end

endmodule
