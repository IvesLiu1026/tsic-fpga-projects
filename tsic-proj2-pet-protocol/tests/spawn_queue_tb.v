`timescale 1ns / 1ps

module spawn_queue_tb;
reg clk = 0;
reg resetn = 0;
reg enable = 0;
reg pop = 0;
reg [2:0] pattern_id = 1;

wire [10:0] spawn_data;
wire empty;
wire full;
wire [2:0] level;
reg [10:0] held_data;

always #5 clk = ~clk;

spawn_queue dut (
	.clk(clk),
		.resetn(resetn),
		.enable(enable),
		.pattern_id(pattern_id),
	.pop(pop),
	.spawn_data(spawn_data),
	.empty(empty),
	.full(full),
	.level(level)
);

task pop_one;
	begin
		@(negedge clk); pop = 1;
		@(negedge clk); pop = 0;
	end
endtask

task expect_drop;
	input [3:0] lane;
	input [2:0] obj_type;
	begin
		if (empty || spawn_data[10:7] !== lane || spawn_data[6:3] !== 0 ||
			spawn_data[2:0] !== obj_type)
			$fatal(1, "unexpected route drop lane=%0d type=%0d", spawn_data[10:7], spawn_data[2:0]);
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	enable = 1;
	repeat (2) @(negedge clk);

	if (full || level !== 1)
		$fatal(1, "an enabled route must report one available entry");
	expect_drop(2, 0);

	held_data = spawn_data;
	repeat (4) @(negedge clk);
	if (spawn_data !== held_data || empty)
		$fatal(1, "candidate must remain stable until pop");

	pop_one();
	expect_drop(4, 0);
	pop_one(); expect_drop(6, 1);
	pop_one(); expect_drop(8, 0);
	pop_one(); expect_drop(10, 2);
	pop_one(); expect_drop(8, 3);
	pop_one(); expect_drop(6, 1);
	pop_one(); expect_drop(4, 6);
	pop_one(); expect_drop(2, 0);

	@(negedge clk); pattern_id = 3;
	repeat (2) @(negedge clk);
	expect_drop(3, 0);
	pop_one(); expect_drop(6, 1);
	pop_one(); expect_drop(9, 2);

	@(negedge clk); enable = 0;
	@(negedge clk);
	if (!empty || level !== 0)
		$fatal(1, "a paused route must report empty");

	$display("PASS: stable, learnable stage route generator");
	$finish;
end
endmodule
