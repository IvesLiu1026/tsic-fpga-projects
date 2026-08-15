`timescale 1ns / 1ps
`include "game/game_defs.vh"

module arcade_modes_tb;
localparam MAX_OBJ = 2;
localparam LANE_BITS = 4;
localparam XOFF_BITS = 4;
localparam OBJ_TYPE_BITS = 3;
localparam OBJ_Y_BITS = 10;

reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg action = 0;

wire [9:0] score;
wire [2:0] skill_charge;
wire bullet_active;
wire [2:0] ui_state;
wire [2:0] sector;
wire [2:0] combo_chain;
wire [1:0] code_step;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SPAWN_PERIOD_FRAMES(200),
	.TIMER_START(60),
	.FPS(60),
	.SKILL_ENABLE(1),
	.SKILL_DURATION(3),
	.BOOT_AUTO_START(0)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(1'b0),
	.btn_right(1'b0),
	.btn_jump(1'b0),
	.btn_fire(1'b0),
	.btn_start(1'b0),
	.btn_skill(action),
	.player_x(),
	.player_y(),
	.player_speed(),
	.player_dir(),
	.player_moving(),
	.bullet_active(bullet_active),
	.bullet_x(),
	.bullet_y(),
	.obj_valid_bus(),
	.obj_lane_bus(),
	.obj_xoff_bus(),
	.obj_ypos_bus(),
	.obj_type_bus(),
	.timer(),
	.score(score),
	.timer_bcd(),
	.score_bcd(),
	.high_score_bcd(),
	.skill_charge(skill_charge),
	.skill_timer(),
	.skill_on(),
	.game_over(),
	.ui_state(ui_state),
	.sector(sector),
	.reward_cursor(),
	.combo_chain(combo_chain),
	.code_step(code_step)
);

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

task settle_scan;
	begin
		repeat (4) @(negedge clk);
	end
endtask

task catch_coin;
	input [2:0] coin_type;
	begin
		@(negedge clk);
		dut.obj_valid = 2'b01;
		dut.obj_lane[0] = 7;
		dut.obj_xoff[0] = 0;
		dut.obj_ypos[0] = `PLAYER_Y;
		dut.obj_type[0] = coin_type;
		settle_scan();
		pulse_frame();
	end
endtask

task shoot_hazard;
	begin
		@(negedge clk);
		dut.obj_valid = 2'b01;
		dut.obj_lane[0] = 7;
		dut.obj_xoff[0] = 0;
		dut.obj_ypos[0] = 300;
		dut.obj_type[0] = 3;
		dut.bullet_active = 1;
		dut.bullet_x = 300;
		dut.bullet_y = 300;
		settle_scan();
		pulse_frame();
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);
	press_action();
	if (ui_state !== 1)
		$fatal(1, "action must enter play");

	// Stage 2: five catches build FEVER, then FEVER doubles coin score.
	@(negedge clk); dut.sector = 2;
	catch_coin(0);
	catch_coin(0);
	catch_coin(0);
	catch_coin(0);
	catch_coin(0);
	if (score !== 15 || combo_chain !== 5)
		$fatal(1, "CHAIN must reach five with flat 0/1/2/3/4 bonuses");
	catch_coin(0);
	if (score !== 25 || combo_chain !== 5)
		$fatal(1, "FEVER must double the full five-point chain catch");
	shoot_hazard();
	if (score !== 27 || skill_charge !== 1 || !bullet_active)
		$fatal(1, "FEVER bullets must award two, charge, and pierce");

	// A missed positive object breaks the chain.
	@(negedge clk);
	dut.bullet_active = 0;
	dut.obj_valid = 2'b01;
	dut.obj_lane[0] = 0;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = `UI_TOP - `OBJ_H;
	dut.obj_type[0] = 0;
	settle_scan();
	pulse_frame();
	if (combo_chain !== 0)
		$fatal(1, "missing a positive coin must break CHAIN");

	// Stage 3: exact +1, +3, +5 order pays a ten-point jackpot.
	@(negedge clk);
	dut.sector = 3;
	dut.score = 0;
	dut.obj_valid = 0;
	catch_coin(0);
	if (score !== 1 || code_step !== 1)
		$fatal(1, "CODE +1 must arm step one");
	catch_coin(1);
	if (score !== 4 || code_step !== 2)
		$fatal(1, "CODE +3 must arm step two only after +1");
	catch_coin(2);
	if (score !== 19 || code_step !== 0)
		$fatal(1, "CODE +5 must pay the ten-point jackpot and reset");

	// Stage 4: faster fall, automatic coin x2, Counter, and piercing shots.
	@(negedge clk);
	dut.sector = 4;
	dut.score = 0;
	dut.skill_charge = 0;
	dut.obj_valid = 0;
	catch_coin(1);
	if (score !== 6)
		$fatal(1, "round four must double positive coin value");
	shoot_hazard();
	if (score !== 11 || skill_charge !== 2 || !bullet_active)
		$fatal(1, "round-four close Counter must award five, charge twice, and pierce");

	@(negedge clk);
	dut.bullet_active = 0;
	dut.obj_valid = 2'b01;
	dut.obj_lane[0] = 0;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = 100;
	dut.obj_type[0] = 0;
	pulse_frame();
	if (dut.obj_ypos[0] !== 103)
		$fatal(1, "round-four objects must fall three pixels per frame");

	@(negedge clk);
	dut.obj_valid = 0;
	dut.bullet_active = 0;
	dut.skill_charge = 5;
	press_action();
	if (!dut.skill_on || dut.skill_timer !== 3 || skill_charge !== 0)
		$fatal(1, "full charge must start Overclock in round four");
	catch_coin(1);
	if (score !== 23)
		$fatal(1, "Overclock must double the already boosted round-four coin score");

	$display("PASS: CHAIN, FEVER, CODE, Counter, and Overclock rules");
	$finish;
end
endmodule
