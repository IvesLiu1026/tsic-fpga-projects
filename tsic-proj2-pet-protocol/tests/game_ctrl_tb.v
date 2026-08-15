`timescale 1ns / 1ps

module game_ctrl_tb;
localparam MAX_OBJ = 2;
localparam LANE_BITS = 4;
localparam XOFF_BITS = 4;
localparam OBJ_TYPE_BITS = 3;
localparam OBJ_Y_BITS = 10;

reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg btn_left = 0;
reg btn_right = 0;
reg action = 0;

wire [9:0] player_x;
wire [5:0] player_speed;
wire player_dir;
wire [MAX_OBJ-1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus;
wire [MAX_OBJ*XOFF_BITS-1:0] obj_xoff_bus;
wire [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus;
wire [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus;
wire [7:0] timer;
wire [9:0] score;
wire [11:0] timer_bcd;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [2:0] skill_charge;
wire [7:0] skill_timer;
wire skill_on;
wire game_over;
wire [2:0] ui_state;
wire [2:0] sector;
wire [1:0] reward_cursor;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SPAWN_PERIOD_FRAMES(8),
	.TIMER_START(2),
	.FPS(2),
	.SKILL_ENABLE(1),
	.SKILL_DURATION(3),
	.BOOT_AUTO_START(0)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_jump(1'b0),
	.btn_fire(1'b0),
	.btn_start(1'b0),
	.btn_skill(action),
	.player_x(player_x),
	.player_speed(player_speed),
	.player_dir(player_dir),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_xoff_bus(obj_xoff_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.timer(timer),
	.score(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.game_over(game_over),
	.ui_state(ui_state),
	.sector(sector),
	.reward_cursor(reward_cursor)
);

task press_left;
	begin
		@(negedge clk); btn_left = 1;
		@(negedge clk); btn_left = 0;
		@(negedge clk);
	end
endtask

task press_right;
	begin
		@(negedge clk); btn_right = 1;
		@(negedge clk); btn_right = 0;
		@(negedge clk);
	end
endtask

task press_action;
	begin
		@(negedge clk); action = 1;
		@(negedge clk); action = 0;
		@(negedge clk);
	end
endtask

task pulse_frame;
	begin
		@(negedge clk); frame_tick = 1;
		@(negedge clk); frame_tick = 0;
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);

	if (ui_state !== 0 || reward_cursor !== 0)
		$fatal(1, "reset must open the title with START selected");

	press_left();
	if (reward_cursor !== 1)
		$fatal(1, "left/right must select BEST on the title");

	press_action();
	if (ui_state !== 4)
		$fatal(1, "action must open BEST when BEST is selected");

	press_action();
	if (ui_state !== 0 || reward_cursor !== 0)
		$fatal(1, "action on BEST must return to the title");

	press_action();
	if (ui_state !== 1 || sector !== 1)
		$fatal(1, "action must start round one");

	repeat (4) pulse_frame();
	if (ui_state !== 2)
		$fatal(1, "round timeout must open reward selection");

	press_right();
	if (reward_cursor !== 0)
		$fatal(1, "stage clear must not hide progression behind a perk cursor");

	press_action();
	if (ui_state !== 1 || sector !== 2 || player_speed !== 8)
		$fatal(1, "action must continue to round two without a stat perk");

	force dut.skill_charge = 5;
	press_action();
	release dut.skill_charge;
	if (skill_on)
		$fatal(1, "Overclock must remain locked before round four");

	@(negedge clk);
	dut.bullet_active = 0;
	dut.sector = 4;
	force dut.skill_charge = 5;
	press_action();
	release dut.skill_charge;
	if (!skill_on || skill_timer !== 3)
		$fatal(1, "action must trigger Overclock at full charge in round four");

	$display("PASS: title, automatic tech unlock, and Overclock gating");
	$finish;
end
endmodule
