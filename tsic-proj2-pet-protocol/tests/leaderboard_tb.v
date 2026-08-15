`timescale 1ns / 1ps

module leaderboard_tb;
reg clk = 0;
reg resetn = 0;

wire [11:0] first_bcd;
wire [11:0] second_bcd;
wire [11:0] third_bcd;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(2),
	.SPAWN_PERIOD_FRAMES(200),
	.TIMER_START(60),
	.FPS(60),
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
	.player_x(),
	.player_y(),
	.player_speed(),
	.player_dir(),
	.player_moving(),
	.bullet_active(),
	.bullet_x(),
	.bullet_y(),
	.obj_valid_bus(),
	.obj_lane_bus(),
	.obj_xoff_bus(),
	.obj_ypos_bus(),
	.obj_type_bus(),
	.timer(),
	.score(),
	.timer_bcd(),
	.score_bcd(),
	.high_score_bcd(first_bcd),
	.rank2_bcd(second_bcd),
	.rank3_bcd(third_bcd),
	.skill_charge(),
	.skill_timer(),
	.skill_on(),
	.game_over(),
	.ui_state(),
	.sector(),
	.reward_cursor(),
	.combo_chain(),
	.code_step()
);

task record_score;
	input [9:0] value;
	begin
		@(negedge clk);
		dut.state = 3;
		dut.score = value;
		dut.result_recorded = 0;
		repeat (4) @(negedge clk);
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);

	record_score(40);
	record_score(90);
	record_score(60);
	record_score(20);

	if (first_bcd !== 12'h090 || second_bcd !== 12'h060 || third_bcd !== 12'h040)
		$fatal(1, "Top 3 must insert each completed run in descending order");

	$display("PASS: persistent Top 3 leaderboard insertion");
	$finish;
end
endmodule
