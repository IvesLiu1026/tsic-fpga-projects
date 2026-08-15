`timescale 1ns / 1ps
`include "game/dino_defs.vh"

module dino_game_ctrl_tb;
localparam MAX_OBJ = 2;
localparam LANE_BITS = 3;
localparam OBJ_Y_BITS = 10;

reg clk = 1'b0;
reg resetn = 1'b0;
reg frame_tick = 1'b0;
reg btn_left = 1'b0;
reg btn_right = 1'b0;
reg btn_start = 1'b0;
reg btn_skill = 1'b0;
reg play_request = 1'b0;
reg skin_request = 1'b0;
reg skin_done = 1'b0;
reg skin_cancel = 1'b0;

wire [2:0] game_state;
wire [4:0] transition_timer;
wire [9:0] player_x;
wire player_dir;
wire [MAX_OBJ-1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus;
wire [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus;
wire [MAX_OBJ*3-1:0] obj_type_bus;
wire [7:0] timer;
wire [9:0] score;
wire [11:0] timer_bcd;
wire [11:0] score_bcd;
wire [11:0] high_score_bcd;
wire [3:0] shield_seconds;
wire [5:0] feedback_timer;
wire [2:0] feedback_kind;
wire feedback_negative;
wire [3:0] feedback_value;
wire [7:0] animation_phase;

always #5 clk = ~clk;

dino_game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.TIMER_START(4),
	.FPS(2),
	.PLAYER_START_X(288),
	.PLAYER_SPEED(6),
	.TRANSITION_FRAMES(2),
	.FEEDBACK_FRAMES(3)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_start(btn_start),
	.btn_skill(btn_skill),
	.play_request(play_request),
	.skin_request(skin_request),
	.skin_done(skin_done),
	.skin_cancel(skin_cancel),
	.game_state(game_state),
	.transition_timer(transition_timer),
	.player_x(player_x),
	.player_dir(player_dir),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.timer(timer),
	.score(score),
	.timer_bcd(timer_bcd),
	.score_bcd(score_bcd),
	.high_score_bcd(high_score_bcd),
	.shield_seconds(shield_seconds),
	.feedback_timer(feedback_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_value(feedback_value),
	.animation_phase(animation_phase)
);

task expect_int;
	input integer actual;
	input integer expected;
	input [8*96-1:0] label;
	begin
		if (actual !== expected) begin
			$display("FAIL: %0s expected %0d, got %0d", label, expected, actual);
			$fatal(1);
		end
	end
endtask

task frame_once;
	begin
		@(negedge clk);
		frame_tick = 1'b1;
		@(posedge clk);
		#1;
		@(negedge clk);
		frame_tick = 1'b0;
	end
endtask

task pulse_play_request;
	begin
		@(negedge clk);
		play_request = 1'b1;
		@(posedge clk);
		#1;
		@(negedge clk);
		play_request = 1'b0;
		@(posedge clk);
		#1;
	end
endtask

task pulse_start;
	begin
		@(negedge clk);
		btn_start = 1'b1;
		@(posedge clk);
		#1;
		@(negedge clk);
		btn_start = 1'b0;
		@(posedge clk);
		#1;
	end
endtask

task pulse_skill;
	begin
		@(negedge clk);
		btn_skill = 1'b1;
		@(posedge clk);
		#1;
		@(negedge clk);
		btn_skill = 1'b0;
		@(posedge clk);
		#1;
	end
endtask

task prepare_collision;
	input [2:0] hit_type;
	input [9:0] initial_score;
	input [7:0] initial_timer;
	input [3:0] initial_shield;
	begin
		@(negedge clk);
		dut.game_state = `DINO_STATE_PLAY;
		dut.player_x = 10'd24;
		dut.score = initial_score;
		dut.timer = initial_timer;
		dut.shield_seconds = initial_shield;
		dut.second_frame_count = 0;
		dut.spawn_count = 6'd20;
		dut.obj_valid_bus = 0;
		dut.obj_lane[0] = 0;
		dut.obj_ypos[0] = 10'd350;
		dut.obj_type[0] = hit_type;
		dut.obj_valid_bus[0] = 1'b1;
		dut.obj_lane[1] = 0;
		dut.obj_ypos[1] = 0;
		dut.obj_type[1] = 0;
	end
endtask

task check_score_hit;
	input [2:0] hit_type;
	input [9:0] initial_score;
	input [9:0] expected_score;
	input expected_negative;
	input [3:0] expected_value;
	begin
		prepare_collision(hit_type, initial_score, 8'd50, 4'd0);
		frame_once();
		expect_int(score, expected_score, "collision score result");
		expect_int(obj_valid_bus[0], 0, "collided object is consumed");
		expect_int(feedback_timer, 3, "collision starts feedback timer");
		expect_int(feedback_kind, hit_type, "collision feedback kind");
		expect_int(feedback_negative, expected_negative, "collision feedback sign");
		expect_int(feedback_value, expected_value, "collision feedback magnitude");
	end
endtask

integer frozen_player;
integer frozen_timer;
integer frozen_score;
integer frozen_y;
integer frozen_shield;
integer frozen_feedback;

initial begin
	repeat (3) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;
	@(posedge clk);
	#1;

	expect_int(game_state, `DINO_STATE_TITLE, "reset enters title");
	expect_int(player_x, 288, "reset player position");
	expect_int(timer, 4, "reset timer");
	expect_int(score, 0, "reset score");

	// Start wipe uses the reduced two-frame parameter.
	pulse_play_request();
	expect_int(game_state, `DINO_STATE_START, "play request enters start wipe");
	frame_once();
	expect_int(game_state, `DINO_STATE_START, "first start transition frame");
	expect_int(transition_timer, 1, "start transition increments");
	frame_once();
	expect_int(game_state, `DINO_STATE_PLAY, "second start transition enters play");
	expect_int(transition_timer, 0, "start transition clears");

	// Movement is level-driven per frame and clamps at both screen edges.
	@(negedge clk);
	dut.timer = 8'd50;
	dut.second_frame_count = 0;
	btn_right = 1'b1;
	frame_once();
	expect_int(player_x, 294, "right moves by configured speed");
	frame_once();
	expect_int(player_x, 300, "held right moves once per frame");
	@(negedge clk);
	btn_left = 1'b1;
	frame_once();
	expect_int(player_x, 300, "simultaneous movement is neutral");
	@(negedge clk);
	btn_right = 1'b0;
	frame_once();
	expect_int(player_x, 294, "left moves by configured speed");
	@(negedge clk);
	btn_left = 1'b0;
	dut.player_x = 10'd2;
	btn_left = 1'b1;
	frame_once();
	expect_int(player_x, 0, "left movement clamps at zero");
	@(negedge clk);
	btn_left = 1'b0;
	dut.player_x = 10'd578;
	btn_right = 1'b1;
	frame_once();
	expect_int(player_x, 576, "right movement clamps at player max");
	@(negedge clk);
	btn_right = 1'b0;

	// Pause freezes gameplay data even while frame ticks continue.
	@(negedge clk);
	dut.game_state = `DINO_STATE_PLAY;
	dut.player_x = 10'd200;
	dut.timer = 8'd20;
	dut.score = 10'd7;
	dut.shield_seconds = 4'd3;
	dut.feedback_timer = 6'd2;
	dut.second_frame_count = 1;
	dut.obj_valid_bus = 2'b01;
	dut.obj_lane[0] = 0;
	dut.obj_ypos[0] = 10'd100;
	dut.obj_type[0] = `DINO_TYPE_BERRY;
	pulse_skill();
	expect_int(game_state, `DINO_STATE_PAUSE, "skill edge pauses play");
	frozen_player = player_x;
	frozen_timer = timer;
	frozen_score = score;
	frozen_y = dut.obj_ypos[0];
	frozen_shield = shield_seconds;
	frozen_feedback = feedback_timer;
	repeat (3) frame_once();
	expect_int(game_state, `DINO_STATE_PAUSE, "pause remains active");
	expect_int(player_x, frozen_player, "pause freezes player");
	expect_int(timer, frozen_timer, "pause freezes timer");
	expect_int(score, frozen_score, "pause freezes score");
	expect_int(dut.obj_ypos[0], frozen_y, "pause freezes falling objects");
	expect_int(shield_seconds, frozen_shield, "pause freezes shield time");
	expect_int(feedback_timer, frozen_feedback, "pause freezes feedback time");
	pulse_skill();
	expect_int(game_state, `DINO_STATE_PLAY, "skill edge resumes play");

	// All five score object effects, including floor clamp.
	check_score_hit(`DINO_TYPE_BERRY, 10'd10, 10'd11, 1'b0, 4'd1);
	check_score_hit(`DINO_TYPE_EGG, 10'd10, 10'd13, 1'b0, 4'd3);
	check_score_hit(`DINO_TYPE_FOSSIL, 10'd10, 10'd15, 1'b0, 4'd5);
	check_score_hit(`DINO_TYPE_ROCK, 10'd20, 10'd17, 1'b1, 4'd3);
	check_score_hit(`DINO_TYPE_METEOR, 10'd4, 10'd0, 1'b1, 4'd5);

	// Hourglass addition saturates at the documented two-digit cap.
	prepare_collision(`DINO_TYPE_TIME, 10'd25, 8'd98, 4'd0);
	frame_once();
	expect_int(timer, 99, "hourglass caps timer at 99");
	expect_int(score, 25, "hourglass does not change score");
	expect_int(feedback_kind, `DINO_TYPE_TIME, "hourglass feedback kind");
	expect_int(feedback_value, 5, "hourglass feedback value");

	// Shield pickup grants five seconds; a hazard consumes it instead of score.
	prepare_collision(`DINO_TYPE_SHIELD, 10'd42, 8'd50, 4'd0);
	frame_once();
	expect_int(shield_seconds, 5, "shield pickup grants five seconds");
	expect_int(score, 42, "shield pickup does not change score");
	expect_int(feedback_kind, `DINO_TYPE_SHIELD, "shield pickup feedback kind");

	prepare_collision(`DINO_TYPE_ROCK, 10'd42, 8'd50, 4'd4);
	frame_once();
	expect_int(shield_seconds, 0, "rock consumes active shield");
	expect_int(score, 42, "shield blocks rock score damage");
	expect_int(feedback_kind, `DINO_TYPE_SHIELD, "blocked hazard reports shield feedback");
	expect_int(feedback_negative, 0, "blocked hazard is not negative feedback");

	// Two reduced-FPS seconds expire the timer, then the wipe reaches OVER.
	@(negedge clk);
	dut.game_state = `DINO_STATE_PLAY;
	dut.obj_valid_bus = 0;
	dut.timer = 8'd2;
	dut.score = 10'd37;
	dut.high_score = 10'd12;
	dut.second_frame_count = 1;
	dut.spawn_count = 6'd20;
	frame_once();
	expect_int(game_state, `DINO_STATE_PLAY, "timer remains playing at one second");
	expect_int(timer, 1, "timer decrements to one");
	frame_once();
	expect_int(timer, 1, "only every FPS frame decrements timer");
	frame_once();
	expect_int(game_state, `DINO_STATE_OVER_WIPE, "zero timer enters game-over wipe");
	expect_int(timer, 0, "expired timer is zero");
	expect_int(high_score_bcd, 12'h037, "game over records high score");
	frame_once();
	expect_int(game_state, `DINO_STATE_OVER_WIPE, "first over transition frame");
	frame_once();
	expect_int(game_state, `DINO_STATE_OVER, "second over transition reaches result");

	// Retry is edge-triggered and resets the round before the start wipe.
	pulse_start();
	expect_int(game_state, `DINO_STATE_START, "start retries from game over");
	expect_int(player_x, 288, "retry resets player");
	expect_int(timer, 4, "retry resets timer");
	expect_int(score, 0, "retry resets score");
	expect_int(obj_valid_bus, 0, "retry clears objects");
	frame_once();
	frame_once();
	expect_int(game_state, `DINO_STATE_PLAY, "retry transition returns to play");

	$display("PASS: dino_game_ctrl_tb");
	$finish;
end

initial begin
	#100000;
	$fatal(1, "FAIL: dino_game_ctrl_tb timeout");
end
endmodule
