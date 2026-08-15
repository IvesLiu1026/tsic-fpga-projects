`timescale 1ns / 1ps
`include "game/game_defs.vh"

module air_game_ctrl_tb;
localparam MAX_ENEMY = 3;
localparam MAX_PSHOT = 2;
localparam MAX_ESHOT = 2;

reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg btn_left = 0;
reg btn_right = 0;
reg btn_up = 0;
reg btn_down = 0;
reg btn_fire = 0;
reg btn_start = 0;

wire [9:0] player_x;
wire [9:0] player_y;
wire [1:0] player_hp;
wire shoot_unlocked;
wire player_flash;
wire [MAX_ENEMY-1:0] enemy_valid_bus;
wire [MAX_ENEMY*10-1:0] enemy_x_bus;
wire [MAX_ENEMY*10-1:0] enemy_y_bus;
wire [MAX_PSHOT-1:0] pshot_valid_bus;
wire [MAX_PSHOT*10-1:0] pshot_x_bus;
wire [MAX_PSHOT*10-1:0] pshot_y_bus;
wire [MAX_ESHOT-1:0] eshot_valid_bus;
wire [MAX_ESHOT*10-1:0] eshot_x_bus;
wire [MAX_ESHOT*10-1:0] eshot_y_bus;
wire pickup_valid;
wire [9:0] pickup_x;
wire [9:0] pickup_y;
wire [9:0] score;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [11:0] survival_bcd;
wire game_over;

always #5 clk = ~clk;

air_game_ctrl #(
	.MAX_ENEMY(MAX_ENEMY),
	.MAX_PSHOT(MAX_PSHOT),
	.MAX_ESHOT(MAX_ESHOT),
	.FPS(4),
	.DAMAGE_IFRAMES(3),
	.FIRE_PERIOD(2),
	.ENEMY_SPAWN_FIRST(200),
	.ENEMY_SPAWN_PERIOD(20),
	.ENEMY_FIRE_FIRST(200),
	.ENEMY_FIRE_PERIOD(3),
	.UNLOCK_FIRST(3),
	.UNLOCK_RETRY(2)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_up(btn_up),
	.btn_down(btn_down),
	.btn_fire(btn_fire),
	.btn_start(btn_start),
	.player_x(player_x),
	.player_y(player_y),
	.player_hp(player_hp),
	.shoot_unlocked(shoot_unlocked),
	.player_flash(player_flash),
	.enemy_valid_bus(enemy_valid_bus),
	.enemy_x_bus(enemy_x_bus),
	.enemy_y_bus(enemy_y_bus),
	.pshot_valid_bus(pshot_valid_bus),
	.pshot_x_bus(pshot_x_bus),
	.pshot_y_bus(pshot_y_bus),
	.eshot_valid_bus(eshot_valid_bus),
	.eshot_x_bus(eshot_x_bus),
	.eshot_y_bus(eshot_y_bus),
	.pickup_valid(pickup_valid),
	.pickup_x(pickup_x),
	.pickup_y(pickup_y),
	.score(score),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.survival_bcd(survival_bcd),
	.game_over(game_over)
);

task pulse_frame;
	begin
		@(negedge clk); frame_tick = 1;
		@(negedge clk); frame_tick = 0;
		repeat (3) @(negedge clk);
	end
endtask

task settle_scan;
	begin
		repeat (32) @(negedge clk);
	end
endtask

task press_start;
	begin
		@(negedge clk); btn_start = 1;
		pulse_frame();
		btn_start = 0;
		pulse_frame();
	end
endtask

task pulse_reset;
	begin
		@(negedge clk); resetn = 0;
		repeat (2) @(negedge clk);
		resetn = 1;
		repeat (2) @(negedge clk);
	end
endtask

integer frozen_x;
integer frozen_y;
initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);

	if (player_x !== `PLAYER_START_X || player_y !== `PLAYER_START_Y ||
		player_hp !== 3 || shoot_unlocked || score !== 0 ||
		score_bcd !== 12'h000 || survival_bcd !== 12'h000 ||
		enemy_valid_bus !== 0 || pshot_valid_bus !== 0 ||
		eshot_valid_bus !== 0 || game_over)
		$fatal(1, "reset contract failed");

	btn_left = 1;
	btn_up = 1;
	pulse_frame();
	btn_left = 0;
	btn_up = 0;
	if (player_x !== `PLAYER_START_X - 4 ||
		player_y !== `PLAYER_START_Y - 4)
		$fatal(1, "diagonal movement must update both axes by four");

	btn_left = 1;
	btn_right = 1;
	btn_up = 1;
	btn_down = 1;
	pulse_frame();
	btn_left = 0;
	btn_right = 0;
	btn_up = 0;
	btn_down = 0;
	if (player_x !== `PLAYER_START_X - 4 ||
		player_y !== `PLAYER_START_Y - 4)
		$fatal(1, "opposite directions must cancel");

	@(negedge clk);
	dut.player_x = `PLAY_X0;
	dut.player_y = `PLAY_Y0;
	btn_left = 1;
	btn_up = 1;
	pulse_frame();
	btn_left = 0;
	btn_up = 0;
	if (player_x !== `PLAY_X0 || player_y !== `PLAY_Y0)
		$fatal(1, "top-left bounds must clamp");

	// Production shares ACTION with fire and restart.  A start-level edge
	// during PLAY must never clear the round.
	btn_fire = 1;
	btn_start = 1;
	pulse_frame();
	btn_fire = 0;
	btn_start = 0;
	if (pshot_valid_bus !== 0 || player_x !== `PLAY_X0 ||
		player_y !== `PLAY_Y0)
		$fatal(1, "locked ACTION must neither allocate a shot nor restart PLAY");

	pulse_reset();
	repeat (4) pulse_frame();
	if (!pickup_valid || shoot_unlocked)
		$fatal(1, "unlock pickup must be guaranteed after the configured wait");
	if (survival_bcd !== 12'h001)
		$fatal(1, "four frames at FPS=4 must advance BCD time to 001");

	@(negedge clk);
	dut.pickup_x = player_x + 4;
	dut.pickup_y = player_y + 4;
	btn_fire = 1;
	btn_start = 1;
	settle_scan();
	pulse_frame();
	if (!shoot_unlocked || pickup_valid || pshot_valid_bus !== 0)
		$fatal(1, "pickup must unlock; firing begins on the following frame");

	pulse_frame();
	btn_fire = 0;
	btn_start = 0;
	if (!pshot_valid_bus[0])
		$fatal(1, "shared ACTION must fire during PLAY without restarting");
	if (pshot_x_bus[9:0] !== player_x + 14 ||
		pshot_y_bus[9:0] !== player_y - `PLAYER_SHOT_H)
		$fatal(1, "shot launch position is wrong");

	pulse_frame();
	if (pshot_y_bus[9:0] !== player_y - `PLAYER_SHOT_H - 8)
		$fatal(1, "player shot must move upward by eight per frame");

	@(negedge clk);
	dut.pshot_x[0] = 200;
	dut.pshot_y[0] = 200;
	dut.enemy_valid[0] = 1;
	dut.enemy_x[0] = 200;
	dut.enemy_y[0] = 200;
	settle_scan();
	pulse_frame();
	if (enemy_valid_bus[0] || pshot_valid_bus[0] ||
		score !== 10 || score_bcd !== 12'h010)
		$fatal(1, "shot hit must remove both slots and add ten");

	@(negedge clk);
	dut.enemy_valid[1] = 1;
	dut.enemy_x[1] = player_x + 4;
	dut.enemy_y[1] = player_y + 4;
	settle_scan();
	pulse_frame();
	if (player_hp !== 2 || enemy_valid_bus[1])
		$fatal(1, "enemy collision must cost one HP and remove enemy");

	@(negedge clk);
	dut.enemy_valid[2] = 1;
	dut.enemy_x[2] = player_x + 4;
	dut.enemy_y[2] = player_y + 4;
	settle_scan();
	pulse_frame();
	if (player_hp !== 2 || enemy_valid_bus[2])
		$fatal(1, "invulnerability must prevent repeated damage");

	repeat (3) pulse_frame();
	@(negedge clk);
	dut.enemy_valid[0] = 1;
	dut.enemy_x[0] = player_x + 4;
	dut.enemy_y[0] = player_y + 4;
	settle_scan();
	pulse_frame();
	if (player_hp !== 1)
		$fatal(1, "damage must resume after invulnerability expires");

	repeat (3) pulse_frame();
	@(negedge clk);
	dut.enemy_valid[1] = 1;
	dut.enemy_x[1] = player_x + 4;
	dut.enemy_y[1] = player_y + 4;
	dut.eshot_valid[0] = 1;
	dut.eshot_x[0] = player_x + 4;
	dut.eshot_y[0] = player_y + 4;
	settle_scan();
	pulse_frame();
	if (player_hp !== 0 || !game_over || eshot_valid_bus[0] ||
		high_score_bcd !== 12'h010)
		$fatal(1, "enemy shot priority must cause one lethal hit and record best");

	frozen_x = player_x;
	frozen_y = player_y;
	btn_right = 1;
	btn_down = 1;
	repeat (2) pulse_frame();
	btn_right = 0;
	btn_down = 0;
	if (player_x !== frozen_x || player_y !== frozen_y || score !== 10)
		$fatal(1, "OVER must freeze gameplay");

	press_start();
	if (player_hp !== 3 || shoot_unlocked || score !== 0 || game_over ||
		enemy_valid_bus !== 0 || pshot_valid_bus !== 0 ||
		eshot_valid_bus !== 0 || high_score_bcd !== 12'h010)
		$fatal(1, "restart must clear the run while preserving best score");

	@(negedge clk);
	dut.shoot_unlocked = 1;
	dut.score = 995;
	dut.pshot_valid[0] = 1;
	dut.pshot_x[0] = 200;
	dut.pshot_y[0] = 200;
	dut.enemy_valid[0] = 1;
	dut.enemy_x[0] = 200;
	dut.enemy_y[0] = 200;
	settle_scan();
	pulse_frame();
	if (score !== 999 || score_bcd !== 12'h999)
		$fatal(1, "binary and BCD score must both saturate at 999");

	pulse_reset();
	@(negedge clk);
	dut.enemy_valid[0] = 1;
	dut.enemy_x[0] = 100;
	dut.enemy_y[0] = 100;
	dut.enemy_fire_cursor = 0;
	dut.enemy_fire_cnt = 0;
	pulse_frame();
	if (!eshot_valid_bus[0] || eshot_x_bus[9:0] !== 113 ||
		eshot_y_bus[9:0] !== 132)
		$fatal(1, "enemy global fire scheduler must launch from the selected enemy");

	pulse_frame();
	if (eshot_y_bus[9:0] !== 136)
		$fatal(1, "enemy shot must move downward by four");

	@(negedge clk);
	dut.eshot_x[0] = player_x + 4;
	dut.eshot_y[0] = player_y + 4;
	dut.damage_timer = 0;
	settle_scan();
	pulse_frame();
	if (player_hp !== 2 || eshot_valid_bus[0])
		$fatal(1, "enemy shot must damage player and be consumed");

	$display("PASS: movement, bounds, shared ACTION, unlock, shooting, collisions, HP, score, enemy fire, restart");
	$finish;
end
endmodule
