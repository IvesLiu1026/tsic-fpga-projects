`timescale 1ns / 1ps

module boot_auto_start_tb;
reg clk = 0;
reg resetn = 0;
wire [2:0] ui_state;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(1),
	.FPS(2),
	.TIMER_START(2),
	.SPAWN_PERIOD_FRAMES(8),
	.BOOT_AUTO_START(0)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(1'b0),
	.btn_left(1'b0),
	.btn_right(1'b0),
	.btn_jump(1'b0),
	.btn_fire(1'b0),
	.btn_start(1'b0),
	.btn_skill(1'b0),
	.ui_state(ui_state)
);

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);

	if (ui_state !== 0)
		$fatal(1, "new FPGA configuration must wait on the TSIC PROJECT title");

	$display("PASS: FPGA boot waits on the title screen");
	$finish;
end
endmodule
