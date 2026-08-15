`timescale 1ns / 1ps
`include "game/game_defs.vh"

module combat_controls_tb;
localparam MAX_OBJ = 3;
localparam LANE_BITS = 4;
localparam XOFF_BITS = 4;
localparam OBJ_TYPE_BITS = 3;
localparam OBJ_Y_BITS = 10;

reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg btn_left = 0;
reg btn_right = 0;
reg btn_jump = 0;
reg btn_fire = 0;
reg btn_start = 0;
reg btn_skill = 0;

wire [9:0] player_x;
wire [9:0] player_y;
wire bullet_active;
wire [9:0] bullet_x;
wire [9:0] bullet_y;
wire [MAX_OBJ-1:0] obj_valid_bus;
wire [7:0] timer;
wire [9:0] score;
wire [2:0] skill_charge;
wire [7:0] skill_timer;
wire skill_on;
wire [2:0] ui_state;
wire [1:0] style_event;
wire [4:0] style_timer;
wire [1:0] feedback_kind;
wire feedback_negative;
wire [7:0] feedback_bcd;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SPAWN_PERIOD_FRAMES(200),
	.TIMER_START(30),
	.FPS(4),
	.SKILL_ENABLE(1),
	.SKILL_DURATION(3),
	.BOOT_AUTO_START(0)
) dut (
	.clk(clk),
	.resetn(resetn),
	.frame_tick(frame_tick),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_jump(btn_jump),
	.btn_fire(btn_fire),
	.btn_start(btn_start),
	.btn_skill(btn_skill),
	.player_x(player_x),
	.player_y(player_y),
	.player_speed(),
	.player_dir(),
	.bullet_active(bullet_active),
	.bullet_x(bullet_x),
	.bullet_y(bullet_y),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(),
	.obj_xoff_bus(),
	.obj_ypos_bus(),
	.obj_type_bus(),
	.timer(timer),
	.score(score),
	.timer_bcd(),
	.score_bcd(),
	.high_score_bcd(),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.game_over(),
	.ui_state(ui_state),
	.sector(),
	.reward_cursor(),
	.style_event(style_event),
	.style_timer(style_timer),
	.feedback_kind(feedback_kind),
	.feedback_negative(feedback_negative),
	.feedback_bcd(feedback_bcd)
);

task press_start;
	begin
		@(negedge clk); btn_start = 1;
		@(negedge clk); btn_start = 0;
		@(negedge clk);
	end
endtask

task press_fire;
	begin
		@(negedge clk); btn_fire = 1;
		@(negedge clk); btn_fire = 0;
		@(negedge clk);
	end
endtask

task press_skill;
	begin
		@(negedge clk); btn_skill = 1;
		@(negedge clk); btn_skill = 0;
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
		repeat (3) @(negedge clk);
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);
	press_start();

	if (ui_state !== 1)
		$fatal(1, "action must enter play");

	press_fire();
	if (!bullet_active || bullet_x !== player_x + 29 || bullet_y !== `PLAYER_Y - 14)
		$fatal(1, "action must launch a pulse bullet from the player");

	pulse_frame();
	if (!bullet_active || bullet_y !== `PLAYER_Y - 26)
		$fatal(1, "active bullet must travel upward once per frame");

	@(negedge clk);
	dut.bullet_active = 0;
	btn_jump = 1;
	pulse_frame();
	if (player_y !== `PLAYER_Y - 8 || dut.jump_phase === 0)
		$fatal(1, "the dedicated jump button must start a jump");
	pulse_frame();
	pulse_frame();
	btn_jump = 0;
	pulse_frame();
	if (player_y !== `PLAYER_Y - 28 || dut.jump_phase !== 9)
		$fatal(1, "holding jump must produce a higher jump");
	settle_scan();

	// Descending into the side of a hazard is damage, not a free stomp.
	@(negedge clk);
	dut.sector = 2;
	dut.jump_phase = 14;
	dut.score = 10;
	dut.obj_valid = 3'b001;
	dut.obj_lane[0] = 7;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = player_y + 20;
	dut.obj_type[0] = 3;
	settle_scan();
	pulse_frame();
	if (score !== 7 || style_event !== 0 || !feedback_negative || feedback_bcd !== 8'h03)
		$fatal(1, "a descending side hit must show a clear -03 damage event");

	// Only a feet-first contact inside the top band earns BOUNCE.
	@(negedge clk);
	dut.score = 0;
	dut.jump_phase = 14;
	dut.obj_valid = 3'b001;
	dut.obj_lane[0] = 7;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = player_y + 48;
	dut.obj_type[0] = 3;
	settle_scan();
	pulse_frame();
	if (score !== 3 || obj_valid_bus[0] || dut.jump_phase !== 9 ||
		style_event !== 2 || style_timer === 0 || feedback_negative ||
		feedback_kind !== 0 || feedback_bcd !== 8'h03)
		$fatal(1, "descending stomp must score three and rebound");

	@(negedge clk);
	dut.player_y = `PLAYER_Y;
	dut.jump_phase = 0;
	dut.obj_valid = 3'b010;
	dut.obj_lane[1] = 7;
	dut.obj_xoff[1] = 0;
	dut.obj_ypos[1] = 300;
	dut.obj_type[1] = 4;
	dut.bullet_active = 1;
	dut.bullet_x = 300;
	dut.bullet_y = 300;
	settle_scan();
	pulse_frame();
	if (score !== 5 || skill_charge !== 1 || obj_valid_bus[1] || bullet_active ||
		feedback_negative || feedback_bcd !== 8'h02)
		$fatal(1, "safe ranged hit must award two points and one charge");

	@(negedge clk);
	dut.sector = 3;
	dut.obj_valid = 3'b100;
	dut.obj_lane[2] = 7;
	dut.obj_xoff[2] = 0;
	dut.obj_ypos[2] = 300;
	dut.obj_type[2] = 3;
	dut.bullet_active = 1;
	dut.bullet_x = 300;
	dut.bullet_y = 300;
	settle_scan();
	pulse_frame();
	if (score !== 10 || skill_charge !== 3 || style_event !== 3 || style_timer === 0 ||
		feedback_negative || feedback_bcd !== 8'h05)
		$fatal(1, "close Counter must award five, two charge, and feedback");

	// Non-score pickups use explicit blue TIME and yellow ENERGY event kinds.
	@(negedge clk);
	dut.frame_cnt = 0;
	dut.timer = 20;
	dut.player_y = `PLAYER_Y;
	dut.jump_phase = 0;
	dut.obj_valid = 3'b001;
	dut.obj_lane[0] = 7;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = `PLAYER_Y + 16;
	dut.obj_type[0] = 5;
	settle_scan();
	pulse_frame();
	if (timer !== 23 || feedback_kind !== 1 || feedback_negative || feedback_bcd !== 8'h03)
		$fatal(1, "time pickup must show T+03 and add three seconds");

	@(negedge clk);
	dut.frame_cnt = 0;
	dut.skill_charge = 3;
	dut.obj_valid = 3'b001;
	dut.obj_lane[0] = 7;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = `PLAYER_Y + 16;
	dut.obj_type[0] = 6;
	settle_scan();
	pulse_frame();
	if (skill_charge !== 4 || feedback_kind !== 2 || feedback_negative || feedback_bcd !== 8'h01)
		$fatal(1, "energy pickup must show E+01 and add one charge");

	@(negedge clk);
	dut.sector = 4;
	dut.obj_valid = 3'b111;
	dut.obj_type[0] = 3;
	dut.obj_type[1] = 0;
	dut.obj_type[2] = 4;
	dut.skill_charge = 5;
	press_skill();
	if (obj_valid_bus !== 3'b111 || skill_charge !== 0 || !skill_on || skill_timer !== 3)
		$fatal(1, "Overclock must accelerate play without clearing the field");

	@(negedge clk);
	dut.obj_ypos[0] = 100;
	pulse_frame();
	if (dut.obj_ypos[0] !== 104)
		$fatal(1, "Overclock must accelerate round-four fall speed to four pixels");

	btn_start = 1;
	repeat (4) pulse_frame();
	btn_start = 0;
	if (ui_state !== 0)
		$fatal(1, "holding the board START button must return to the title");

	$display("PASS: five-button combat, fair hitboxes, feedback, and home control");
	$finish;
end
endmodule
