`timescale 1ns / 1ps
`include "game/game_defs.vh"

module object_slots_tb;
localparam MAX_OBJ = 3;
localparam LANE_BITS = 4;
localparam XOFF_BITS = 4;
localparam OBJ_TYPE_BITS = 3;
localparam OBJ_Y_BITS = 10;

reg clk = 0;
reg resetn = 0;
reg frame_tick = 0;
reg action = 0;

wire [MAX_OBJ-1:0] obj_valid_bus;
wire [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus;
wire [MAX_OBJ*XOFF_BITS-1:0] obj_xoff_bus;
wire [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus;
wire [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus;
wire [2:0] ui_state;

always #5 clk = ~clk;

game_ctrl #(
	.MAX_OBJ(MAX_OBJ),
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS),
	.OBJ_Y_BITS(OBJ_Y_BITS),
	.SPAWN_PERIOD_FRAMES(200),
	.TIMER_START(30),
	.FPS(60),
	.SKILL_ENABLE(0),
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
	.player_speed(),
	.player_dir(),
	.obj_valid_bus(obj_valid_bus),
	.obj_lane_bus(obj_lane_bus),
	.obj_xoff_bus(obj_xoff_bus),
	.obj_ypos_bus(obj_ypos_bus),
	.obj_type_bus(obj_type_bus),
	.timer(),
	.score(),
	.timer_bcd(),
	.score_bcd(),
	.high_score_bcd(),
	.skill_charge(),
	.skill_timer(),
	.skill_on(),
	.game_over(),
	.ui_state(ui_state),
	.sector(),
	.reward_cursor()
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
		repeat (3) @(negedge clk);
	end
endtask

initial begin
	repeat (3) @(negedge clk);
	resetn = 1;
	repeat (2) @(negedge clk);
	press_action();

	if (ui_state !== 1)
		$fatal(1, "action must enter play before the slot test");

	@(negedge clk);
	dut.obj_valid = 3'b101;
	dut.obj_lane[0] = 0;
	dut.obj_xoff[0] = 0;
	dut.obj_ypos[0] = 10;
	dut.obj_type[0] = 0;
	dut.obj_lane[2] = 1;
	dut.obj_xoff[2] = 0;
	dut.obj_ypos[2] = 20;
	dut.obj_type[2] = 1;
	settle_scan();
	pulse_frame();

	if (obj_valid_bus !== 3'b101 || dut.obj_ypos[0] !== 12 || dut.obj_ypos[2] !== 22)
		$fatal(1, "valid slots must fall independently across a gap");

	@(negedge clk);
	dut.obj_ypos[0] = `UI_TOP - `OBJ_H;
	settle_scan();
	pulse_frame();

	if (obj_valid_bus !== 3'b100 || dut.obj_ypos[2] !== 24)
		$fatal(1, "ground removal must invalidate only the selected slot");

	settle_scan();
	force dut.spawn_pop = 1'b1;
	pulse_frame();
	release dut.spawn_pop;

	if (obj_valid_bus !== 3'b101 || dut.obj_ypos[0] !== 0)
		$fatal(1, "spawn must fill the first free slot");

	@(negedge clk);
	dut.obj_ypos[2] = `UI_TOP - `OBJ_H;
	settle_scan();
	force dut.spawn_pop = 1'b1;
	pulse_frame();
	release dut.spawn_pop;

	if (obj_valid_bus !== 3'b101 || dut.obj_ypos[2] !== 0)
		$fatal(1, "simultaneous removal and spawn must reuse the removed slot");

	$display("PASS: independent object slots, removal, and refill");
	$finish;
end
endmodule
