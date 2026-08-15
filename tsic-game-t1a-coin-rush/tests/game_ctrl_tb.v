`timescale 1ns / 1ps

module game_ctrl_tb;
localparam integer MAX_OBJ = 4;
localparam integer LANE_BITS = 4;
localparam integer XOFF_BITS = 4;
localparam integer OBJ_TYPE_BITS = 3;
localparam integer OBJ_Y_BITS = 10;
localparam integer TIMER_START = 90;
localparam integer FPS = 4;
localparam integer STAR_DURATION = 8;
localparam integer HURT_COOLDOWN = 4;

reg clk = 1'b0;
reg resetn = 1'b0;
reg frame_tick = 1'b0;
reg btn_left = 1'b0;
reg btn_right = 1'b0;
reg btn_start = 1'b0;
reg btn_skill = 1'b0;

wire [9:0] player_x;
wire [5:0] player_speed;
wire player_dir;
wire player_hurt;
wire [MAX_OBJ-1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus;
wire [MAX_OBJ*XOFF_BITS-1:0] obj_xoff_bus;
wire [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus;
wire [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus;
wire [9:0] obstacle_x;
wire obstacle_dir;
wire [1:0] health;
wire [7:0] timer;
wire [9:0] score;
wire [11:0] timer_bcd;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [2:0] skill_charge;
wire [7:0] skill_timer;
wire skill_on;
wire game_over;
wire game_over_reason;

integer checks = 0;
integer n;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SPAWN_PERIOD_FRAMES(255),
	.TIMER_START(TIMER_START),
	.FPS(FPS),
	.STAR_DURATION(STAR_DURATION),
	.HURT_COOLDOWN_FRAMES(HURT_COOLDOWN),
	.OBSTACLE_SPEED(3),
	.OBSTACLE_START_X(100),
	.OBSTACLE_MIN_X(100),
	.OBSTACLE_MAX_X(106)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_start(btn_start),
	.btn_skill(btn_skill),
	.player_x(player_x),
	.player_speed(player_speed),
	.player_dir(player_dir),
	.player_hurt(player_hurt),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_xoff_bus(obj_xoff_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.obstacle_x(obstacle_x),
	.obstacle_dir(obstacle_dir),
	.health(health),
	.timer(timer),
	.score(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.game_over(game_over),
	.game_over_reason(game_over_reason)
);

task check;
	input condition;
	input [8*96-1:0] label;
	begin
		if (!condition) begin
			$display("FAIL: %0s (t=%0t)", label, $time);
			$fatal(1);
		end
		checks = checks + 1;
	end
endtask

// One frame_tick pulse spans exactly one rising clock edge.
task tick_frame;
	begin
		@(negedge clk);
		frame_tick = 1'b1;
		@(negedge clk);
		frame_tick = 1'b0;
		#1;
	end
endtask

task press_start;
	begin
		@(negedge clk);
		btn_start = 1'b1;
		@(negedge clk);
		btn_start = 1'b0;
		#1;
	end
endtask

// Put one object directly inside the player's collision rectangle.  The
// hierarchy is test-only and avoids waiting hundreds of falling-object frames.
task collide_object;
	input [2:0] kind;
	begin
		@(negedge clk);
		dut.obj_count = 1;
		dut.obj_lane[0] = 4'd7; // x = GAME_X0 + 7*32 = player start x
		dut.obj_xoff[0] = 4'd0;
		dut.obj_ypos[0] = 10'd352;
		dut.obj_type[0] = kind;
		frame_tick = 1'b1;
		@(negedge clk);
		frame_tick = 1'b0;
		#1;
	end
endtask

initial begin
	// Reset starts a playable 90-second round.
	repeat (3) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;
	#1;
	check(timer === 8'd90, "reset loads the 90-second timer");
	check(health === 2'd3, "reset loads three HP");
	check(game_over === 1'b0, "reset starts in play state");
	check(player_speed === 6'd8, "reset loads base run speed");

	// FPS is shortened to four simulation frames per second, while the visible
	// round duration remains the production value of 90 seconds.
	for (n = 0; n < TIMER_START*FPS; n = n + 1)
		tick_frame();
	check(timer === 8'd0, "timer reaches zero after 90 simulated seconds");
	check(game_over === 1'b1, "time expiry ends the round");
	check(game_over_reason === 1'b0, "time expiry reports reason zero");

	// btn_start must fully restart an ended round.
	press_start();
	check(timer === 8'd90, "btn_start reloads the round timer");
	check(health === 2'd3, "btn_start restores health");
	check(game_over === 1'b0, "btn_start returns to play state");
	check(game_over_reason === 1'b0, "btn_start clears the prior end reason");

	// A type-7 pickup activates an eight-second boost.  One extra frame lets
	// the registered player_speed reflect the already-active star, without
	// crossing a one-second boundary at FPS=4.
	collide_object(3'd7);
	check(skill_timer === 8'd8, "type 7 loads an eight-second star timer");
	check(skill_on === 1'b1, "type 7 enables the star skill");
	tick_frame();
	check(player_speed === 6'd12, "active star raises run speed from 8 to 12");
	check(skill_timer === 8'd8, "star timer does not decay before one second");

	// A second star in the same second refreshes, rather than adding or
	// overflowing, the duration.
	collide_object(3'd7);
	check(skill_timer === 8'd8, "same-second star pickup stays capped at eight");
	for (n = 0; n < STAR_DURATION*FPS; n = n + 1)
		tick_frame();
	check(skill_timer === 8'd0, "star timer expires after eight seconds");
	check(skill_on === 1'b0, "expired star turns the skill off");
	check(player_speed === 6'd8, "run speed returns to eight after expiry");

	// Small bombs remove one HP.  A second immediate hit is consumed but does
	// not damage again while hurt cooldown is active.
	press_start();
	collide_object(3'd3);
	check(health === 2'd2, "type 3 bomb removes exactly one HP");
	check(dut.hurt_timer === HURT_COOLDOWN, "bomb starts hurt cooldown");
	collide_object(3'd3);
	check(health === 2'd2, "hurt cooldown blocks an immediate repeated hit");
	check(dut.hurt_timer === HURT_COOLDOWN-1,
		"blocked hit does not restart hurt cooldown");
	for (n = 0; n < HURT_COOLDOWN-1; n = n + 1)
		tick_frame();
	check(dut.hurt_timer === 0, "hurt cooldown counts down to zero");

	// Starting from two HP, a large bomb removes two and ends for damage.
	collide_object(3'd4);
	check(health === 2'd0, "type 4 bomb removes two HP without underflow");
	check(game_over === 1'b1, "zero health ends the round");
	check(game_over_reason === 1'b1, "zero-health ending reports reason one");

	// Star protection applies both to falling bombs and to the horizontally
	// moving obstacle.
	press_start();
	collide_object(3'd7);
	collide_object(3'd4);
	check(health === 2'd3, "active star makes falling bombs harmless");
	@(negedge clk);
	dut.obstacle_x = player_x;
	#1;
	check(dut.obstacle_overlap === 1'b1,
		"test setup overlaps player and horizontal obstacle");
	frame_tick = 1'b1;
	@(negedge clk);
	frame_tick = 1'b0;
	#1;
	check(health === 2'd3, "active star makes horizontal obstacle harmless");

	// Use a tiny deterministic travel range to exercise both endpoint bounces.
	press_start();
	check(obstacle_x === 10'd100 && obstacle_dir === 1'b1,
		"restart places obstacle at its left endpoint moving right");
	tick_frame();
	check(obstacle_x === 10'd103 && obstacle_dir === 1'b1,
		"obstacle advances to the right");
	tick_frame();
	check(obstacle_x === 10'd106 && obstacle_dir === 1'b0,
		"obstacle clamps and reverses at the right endpoint");
	tick_frame();
	check(obstacle_x === 10'd103 && obstacle_dir === 1'b0,
		"obstacle advances back to the left");
	tick_frame();
	check(obstacle_x === 10'd100 && obstacle_dir === 1'b1,
		"obstacle clamps and reverses at the left endpoint");

	$display("PASS: game_ctrl_tb (%0d checks)", checks);
	$finish;
end

initial begin
	#200000;
	$display("FAIL: game_ctrl_tb timeout");
	$fatal(1);
end

endmodule
