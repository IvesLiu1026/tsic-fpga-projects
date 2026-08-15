`timescale 1ns / 1ps
`include "game/game_defs.vh"

module game_ctrl #(
	parameter MAX_OBJ = 16,
	parameter LANE_BITS = 4,
	parameter XOFF_BITS = 4,
	parameter OBJ_TYPE_BITS = 3,
	parameter OBJ_Y_BITS = 10,
	parameter FALL_SPEED = 2,
	parameter SPAWN_PERIOD_FRAMES = 24,
	parameter PLAYER_PICKUP_SIDE_PAD = 6,
	parameter PLAYER_HURT_SIDE_PAD = 12,
	parameter PLAYER_HIT_TOP_PAD = 8,
	parameter PLAYER_HIT_BOTTOM_PAD = 4,
	parameter STOMP_DEPTH = 16,
	parameter PLAYER_START_X = 288,
	parameter PLAYER_SPEED_START = 8,
	parameter TIMER_START = 18,
	parameter TIME_BONUS = 3,
	parameter FPS = 60,
	parameter BULLET_SPEED = 12,
	parameter SKILL_CHARGE_MAX = 5,
	parameter SKILL_ENABLE = 0,
	parameter SKILL_DURATION = 0,
	parameter BOOT_AUTO_START = 0
)(
	input clk,
	input resetn,
	input frame_tick,

	input btn_left,
	input btn_right,
	input btn_jump,
	input btn_fire,
	input btn_start,
	input btn_skill,

	output reg [9:0] player_x,
	output reg [9:0] player_y,
	output reg [5:0] player_speed,
	output reg player_dir,
	output player_moving,
	output reg bullet_active,
	output reg [9:0] bullet_x,
	output reg [9:0] bullet_y,

	output reg [MAX_OBJ              -1:0] obj_valid_bus,
	output reg [MAX_OBJ*LANE_BITS    -1:0] obj_lane_bus,
	output reg [MAX_OBJ*XOFF_BITS    -1:0] obj_xoff_bus,
	output reg [MAX_OBJ*OBJ_Y_BITS   -1:0] obj_ypos_bus,
	output reg [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus,

	output reg [7:0] timer,
	output reg [9:0] score,
	output reg [11:0] timer_bcd,
	output reg [11:0] score_bcd,
	output reg [11:0] high_score_bcd,
	output reg [11:0] rank2_bcd,
	output reg [11:0] rank3_bcd,
	output reg [2:0] skill_charge,
	output [7:0] skill_timer,
	output skill_on,
	output game_over,
	output [2:0] ui_state,
	output reg [2:0] sector,
	output reg [1:0] reward_cursor,
	output reg [2:0] combo_chain,
	output reg [1:0] code_step,
	output reg [1:0] style_event,
	output reg [4:0] style_timer,
	output reg [1:0] feedback_kind,
	output reg feedback_negative,
	output reg [7:0] feedback_bcd
);
localparam S_TITLE  = 3'd0;
localparam S_PLAY   = 3'd1;
localparam S_REWARD = 3'd2;
localparam S_RESULT = 3'd3;
localparam S_BOARD  = 3'd4;
localparam OBJ_IDX_BITS = MAX_OBJ <= 1 ? 1 : $clog2(MAX_OBJ);

localparam TYPE_COIN_1 = 0;
localparam TYPE_COIN_3 = 1;
localparam TYPE_COIN_5 = 2;
localparam TYPE_MINUS3 = 3;
localparam TYPE_MINUS5 = 4;
localparam TYPE_TIME = 5;
localparam TYPE_CHARGE = 6;

localparam STYLE_NONE = 0;
localparam STYLE_APEX = 1;
localparam STYLE_BOUNCE = 2;
localparam STYLE_COUNTER = 3;

localparam FEEDBACK_SCORE = 0;
localparam FEEDBACK_TIME = 1;
localparam FEEDBACK_ENERGY = 2;

localparam [9:0] SCREEN_W = 640;
localparam [9:0] OBJ_GROUND_Y = `UI_TOP - `OBJ_H;
localparam [9:0] PLAYER_MAX_X = SCREEN_W - `PLAYER_W;
localparam [9:0] BULLET_W = 6;
localparam [9:0] BULLET_H = 14;
localparam HOME_COUNT_BITS = $clog2(FPS + 1);

reg [MAX_OBJ-1:0] obj_valid;
reg [LANE_BITS    -1:0] obj_lane [0:MAX_OBJ-1];
reg [XOFF_BITS    -1:0] obj_xoff [0:MAX_OBJ-1];
reg [OBJ_TYPE_BITS-1:0] obj_type [0:MAX_OBJ-1];
reg [OBJ_Y_BITS   -1:0] obj_ypos [0:MAX_OBJ-1];
reg [2:0] state;
reg [2:0] result_recorded;
reg boot_start_pending = BOOT_AUTO_START;

reg [7:0] frame_cnt;
reg [7:0] spawn_cnt;
reg [4:0] jump_phase;
reg jump_armed;
reg [HOME_COUNT_BITS-1:0] home_hold_count;
reg btn_start_q;
reg btn_left_q;
reg btn_right_q;
reg btn_jump_q;
reg btn_fire_q;
reg btn_skill_q;
reg [7:0] spawn_period;
reg free_valid;
reg [OBJ_IDX_BITS-1:0] free_idx;

wire btn_start_rise = btn_start && !btn_start_q;
wire btn_left_rise = btn_left && !btn_left_q;
wire btn_right_rise = btn_right && !btn_right_q;
wire btn_jump_rise = btn_jump && !btn_jump_q;
wire btn_fire_rise = btn_fire && !btn_fire_q;
wire btn_skill_rise = btn_skill && !btn_skill_q;
wire gameplay_action_rise = btn_jump_rise || btn_fire_rise || btn_skill_rise;
wire action_rise = btn_start_rise || gameplay_action_rise;
wire boot_start = boot_start_pending && state == S_TITLE;
wire start_new_run = boot_start ||
	(state == S_TITLE && reward_cursor == 0 && action_rise) ||
	(state == S_RESULT && gameplay_action_rise);
wire reward_confirm = state == S_REWARD && gameplay_action_rise;
wire menu_return = btn_start_rise && state != S_TITLE && state != S_PLAY;
wire home_request = frame_tick && state == S_PLAY && btn_start &&
					home_hold_count == FPS - 1;
wire jump_start = frame_tick && state == S_PLAY && btn_jump &&
	jump_armed && jump_phase == 0;
wire skill_start;
wire skill_btn_active = btn_skill && state == S_PLAY && sector == 4;
wire can_left = player_x > player_speed;
wire can_right = player_x + player_speed < PLAYER_MAX_X;

wire [10:0] spawn_data;
wire spawn_fifo_empty;
wire obj_has_room = free_valid;
wire remove_valid;
wire spawn_pop = frame_tick && state == S_PLAY &&
				  spawn_cnt == 0 && !spawn_fifo_empty &&
				  (obj_has_room || remove_valid);
wire game_step = frame_tick && state == S_PLAY;
wire timer_tick = frame_cnt == FPS - 1;
wire sec_tick = game_step && timer_tick;
wire fever_on = state == S_PLAY && sector == 2 && combo_chain == 5;

assign game_over = state == S_RESULT;
assign ui_state = state;
assign player_moving = state == S_PLAY && (btn_left ^ btn_right);

skill_slot #(
	.ENABLE(SKILL_ENABLE),
	.DURATION(SKILL_DURATION),
	.CHARGE_MAX(SKILL_CHARGE_MAX)
) u_skill_slot (
	.clk(clk),
		.resetn(resetn),
		.sec_tick(sec_tick),
		.restart(start_new_run || reward_confirm || home_request || menu_return),
	.btn_skill(skill_btn_active),
	.skill_charge(skill_charge),
	.skill_timer(skill_timer),
	.skill_on(skill_on),
	.skill_start(skill_start)
);

spawn_queue u_spawn_queue (
	.clk(clk),
	.resetn(resetn),
	.enable(state == S_PLAY),
	.pattern_id(sector),
	.pop(spawn_pop),
	.spawn_data(spawn_data),
	.empty(spawn_fifo_empty)
);

wire [LANE_BITS-1:0] spawn_lane_raw = spawn_data[10:7];
wire [XOFF_BITS-1:0] spawn_xoff_raw = spawn_data[6:3];
wire [OBJ_TYPE_BITS-1:0] spawn_type_raw = spawn_data[2:0];
wire [LANE_BITS-1:0] spawn_lane;
wire [XOFF_BITS-1:0] spawn_xoff;
wire [OBJ_TYPE_BITS-1:0] spawn_type;

spawn_postprocess #(
	.LANE_BITS(LANE_BITS),
	.XOFF_BITS(XOFF_BITS),
	.OBJ_TYPE_BITS(OBJ_TYPE_BITS)
) u_spawn_postprocess (
	.clk(clk),
	.resetn(resetn),
	.fire(spawn_pop),
	.raw_lane(spawn_lane_raw),
	.raw_xoff(spawn_xoff_raw),
	.raw_type(spawn_type_raw),
	.out_lane(spawn_lane),
	.out_xoff(spawn_xoff),
	.out_type(spawn_type)
);

reg [OBJ_IDX_BITS-1:0] scan_idx;
reg hit_valid;
reg [OBJ_IDX_BITS-1:0] hit_idx;
reg bullet_hit_valid;
reg [OBJ_IDX_BITS-1:0] bullet_hit_idx;
reg ground_valid;
reg [OBJ_IDX_BITS-1:0] ground_idx;

function [9:0] obj_x;
	input [LANE_BITS-1:0] lane;
	input [XOFF_BITS-1:0] xoff;
	begin obj_x = `GAME_X0 + ({6'd0, lane} << 5) + {6'd0, xoff}; end
endfunction

wire [9:0] scan_obj_x = obj_x(obj_lane[scan_idx], obj_xoff[scan_idx]);
wire scan_is_hazard = obj_type[scan_idx] == TYPE_MINUS3 ||
	obj_type[scan_idx] == TYPE_MINUS5;
wire [10:0] scan_player_l = player_x +
	(scan_is_hazard ? PLAYER_HURT_SIDE_PAD : PLAYER_PICKUP_SIDE_PAD);
wire [10:0] scan_player_r = player_x + `PLAYER_W -
	(scan_is_hazard ? PLAYER_HURT_SIDE_PAD : PLAYER_PICKUP_SIDE_PAD);
wire [10:0] scan_player_t = player_y +
	(scan_is_hazard ? PLAYER_HIT_TOP_PAD : (PLAYER_HIT_TOP_PAD >> 1));
wire [10:0] scan_player_b = player_y + `PLAYER_H - PLAYER_HIT_BOTTOM_PAD;
wire [10:0] scan_bullet_r = bullet_x + BULLET_W;
wire [10:0] scan_bullet_b = bullet_y + BULLET_H;

// Positions only change at frame_tick, leaving enough pixel clocks to scan the
// object slots with one shared comparator instead of sixteen parallel copies.
always @(posedge clk) begin
	if (!resetn) begin
		scan_idx <= 0;
		hit_valid <= 0;
		hit_idx <= 0;
		bullet_hit_valid <= 0;
		bullet_hit_idx <= 0;
		ground_valid <= 0;
		ground_idx <= 0;
		free_valid <= 1;
		free_idx <= 0;
	end else if (frame_tick || skill_start) begin
		scan_idx <= 0;
		hit_valid <= 0;
		bullet_hit_valid <= 0;
		ground_valid <= 0;
		free_valid <= 0;
	end else begin
		if (scan_idx == MAX_OBJ - 1)
			scan_idx <= 0;
		else
			scan_idx <= scan_idx + 1'b1;

		if (!free_valid && !obj_valid[scan_idx]) begin
			free_valid <= 1;
			free_idx <= scan_idx;
		end
		if (!ground_valid && obj_valid[scan_idx] &&
			obj_ypos[scan_idx] >= OBJ_GROUND_Y) begin
			ground_valid <= 1;
			ground_idx <= scan_idx;
		end
		if (!hit_valid && obj_valid[scan_idx] &&
			scan_player_l < scan_obj_x + `OBJ_W &&
			scan_player_r > scan_obj_x &&
			scan_player_t < obj_ypos[scan_idx] + `OBJ_H &&
			scan_player_b > obj_ypos[scan_idx]) begin
			hit_valid <= 1;
			hit_idx <= scan_idx;
		end
		if (!bullet_hit_valid && bullet_active && obj_valid[scan_idx] &&
			(obj_type[scan_idx] == TYPE_MINUS3 ||
			 obj_type[scan_idx] == TYPE_MINUS5) &&
			bullet_x < scan_obj_x + `OBJ_W && scan_bullet_r > scan_obj_x &&
			bullet_y < obj_ypos[scan_idx] + `OBJ_H &&
			scan_bullet_b > obj_ypos[scan_idx]) begin
			bullet_hit_valid <= 1;
			bullet_hit_idx <= scan_idx;
		end
	end
end

assign remove_valid = bullet_hit_valid || hit_valid || ground_valid;
wire [OBJ_IDX_BITS-1:0] remove_idx = bullet_hit_valid ? bullet_hit_idx :
								 hit_valid ? hit_idx : ground_idx;
wire [OBJ_IDX_BITS-1:0] spawn_idx = remove_valid ? remove_idx : free_idx;
wire hit_coin = hit_valid && obj_type[hit_idx] <= TYPE_COIN_5;
wire hit_hazard = hit_valid &&
	(obj_type[hit_idx] == TYPE_MINUS3 || obj_type[hit_idx] == TYPE_MINUS5);
wire [10:0] player_hurt_bottom = player_y + `PLAYER_H - PLAYER_HIT_BOTTOM_PAD;
wire stomp_hit = hit_hazard && sector >= 2 && jump_phase >= 13 &&
	player_hurt_bottom <= obj_ypos[hit_idx] + STOMP_DEPTH;
wire apex_hit = hit_coin && jump_phase >= 10 && jump_phase <= 15;
wire [9:0] counter_min_y = player_y > 96 ? player_y - 96 : 0;
wire counter_hit = bullet_hit_valid && sector >= 3 &&
	obj_ypos[bullet_hit_idx] >= counter_min_y;
reg [9:0] next_score;
reg [7:0] next_timer;
reg [2:0] next_charge;
reg [2:0] next_combo;
reg [1:0] next_code;
reg coin_score;
reg signed [5:0] score_delta;
reg signed [6:0] score_delta_eff;
reg signed [10:0] score_sum;

function [7:0] to_bcd2;
	input [6:0] value;
	reg [3:0] tens;
	reg [6:0] remainder;
	begin
		tens = 0;
		remainder = value;
		// The largest reachable event is +28 (apex coin during Overclock).
		if (value >= 20) begin tens = 2; remainder = value - 7'd20; end
		else if (value >= 10) begin tens = 1; remainder = value - 7'd10; end
		to_bcd2 = {tens, remainder[3:0]};
	end
endfunction

always @(*) begin
	next_score = score;
	next_timer = timer;
	next_charge = skill_charge;
	next_combo = combo_chain;
	next_code = code_step;
	coin_score = 0;
	score_delta = 0;
	score_delta_eff = 0;
	score_sum = score;

	if (bullet_hit_valid || hit_valid) begin
		if (bullet_hit_valid) begin
			score_delta = counter_hit ? 5 : sector == 4 ? 3 : 2;
			if (counter_hit && skill_charge < SKILL_CHARGE_MAX - 1)
				next_charge = skill_charge + 2;
			else if (skill_charge < SKILL_CHARGE_MAX)
				next_charge = skill_charge + 1;
			if (counter_hit)
				next_combo = combo_chain > 3 ? 5 : combo_chain + 2;
		end else begin
			case (obj_type[hit_idx])
				TYPE_COIN_1: begin score_delta = apex_hit ? 3 : 1; coin_score = 1; end
				TYPE_COIN_3: begin score_delta = apex_hit ? 5 : 3; coin_score = 1; end
				TYPE_COIN_5: begin score_delta = apex_hit ? 7 : 5; coin_score = 1; end
				TYPE_MINUS3: begin
					score_delta = stomp_hit ? 3 : -3;
					if (stomp_hit)
						next_combo = combo_chain > 3 ? 5 : combo_chain + 2;
					else begin next_combo = 0; next_code = 0; end
				end
				TYPE_MINUS5: begin
					score_delta = stomp_hit ? 3 : -5;
					if (stomp_hit)
						next_combo = combo_chain > 3 ? 5 : combo_chain + 2;
					else begin next_combo = 0; next_code = 0; end
				end
				TYPE_TIME: next_timer = timer + TIME_BONUS;
				TYPE_CHARGE:
					if (skill_charge < SKILL_CHARGE_MAX)
						next_charge = skill_charge + 1;
				default: begin
					next_timer = timer;
					next_charge = skill_charge;
				end
			endcase
		end

		if (coin_score && sector != 2 && combo_chain < 5)
			next_combo = combo_chain + 1'b1;

		if (coin_score && sector == 2) begin
			score_delta = score_delta + (combo_chain == 5 ? 4 : combo_chain);
			if (combo_chain < 5)
				next_combo = combo_chain + 1'b1;
		end

		if (coin_score && sector == 3) begin
			case (obj_type[hit_idx])
				TYPE_COIN_1: next_code = 1;
				TYPE_COIN_3: next_code = code_step == 1 ? 2 : 0;
				TYPE_COIN_5: begin
					if (code_step == 2)
						score_delta = score_delta + 10;
					next_code = 0;
				end
				default: next_code = code_step;
			endcase
		end

		score_delta_eff = score_delta;
		if (coin_score && (fever_on || sector == 4))
			score_delta_eff = score_delta_eff <<< 1;
		if (skill_on && score_delta_eff > 0)
			score_delta_eff = score_delta_eff <<< 1;
		score_sum = $signed({1'b0, score}) + score_delta_eff;
		if (score_sum < 0)
			next_score = 0;
		else
			next_score = score_sum[9:0];
	end
end

wire feedback_time_event = hit_valid && !bullet_hit_valid &&
	obj_type[hit_idx] == TYPE_TIME;
wire feedback_energy_event = hit_valid && !bullet_hit_valid &&
	obj_type[hit_idx] == TYPE_CHARGE;
wire [6:0] feedback_score_value = score_delta_eff[6] ?
	(~score_delta_eff + 1'b1) : score_delta_eff;
wire [6:0] feedback_value = feedback_time_event ? TIME_BONUS :
	feedback_energy_event ? (next_charge - skill_charge) : feedback_score_value;
wire [1:0] feedback_kind_next = feedback_time_event ? FEEDBACK_TIME :
	feedback_energy_event ? FEEDBACK_ENERGY : FEEDBACK_SCORE;
wire feedback_negative_next = feedback_kind_next == FEEDBACK_SCORE &&
	score_delta_eff[6];
wire [7:0] feedback_bcd_next = to_bcd2(feedback_value);

wire [OBJ_Y_BITS-1:0] fall_step =
	FALL_SPEED + (sector == 4 ? 1 : 0) + (skill_on ? 1 : 0);
wire [7:0] next_round_timer = TIMER_START;

wire [11:0] score_bcd_next;
wire [11:0] timer_bcd_next;
wire [11:0] rank_compare_value = result_recorded == 1 ? high_score_bcd :
	result_recorded == 2 ? rank2_bcd : rank3_bcd;
wire score_makes_rank = score_bcd >= rank_compare_value;

bin2bcd #(
	.BIN_BITS(10)
) u_score_bcd (
	.bin(score),
	.bcd(score_bcd_next)
);

bin2bcd #(
	.BIN_BITS(8)
) u_timer_bcd (
	.bin(timer),
	.bcd(timer_bcd_next)
);

integer pack_i;

always @(*) begin
	obj_valid_bus = obj_valid;
	obj_lane_bus = 0;
	obj_xoff_bus = 0;
	obj_ypos_bus = 0;
	obj_type_bus = 0;

	for (pack_i = 0; pack_i < MAX_OBJ; pack_i = pack_i + 1) begin
		if (obj_valid[pack_i]) begin
			obj_lane_bus[pack_i*LANE_BITS     +: LANE_BITS]     = obj_lane[pack_i];
			obj_xoff_bus[pack_i*XOFF_BITS     +: XOFF_BITS]     = obj_xoff[pack_i];
			obj_ypos_bus[pack_i*OBJ_Y_BITS    +: OBJ_Y_BITS]    = obj_ypos[pack_i];
			obj_type_bus[pack_i*OBJ_TYPE_BITS +: OBJ_TYPE_BITS] = obj_type[pack_i];
		end
	end
end

integer i;

always @(posedge clk) begin
	if (!resetn) begin
		player_x <= PLAYER_START_X;
		player_y <= `PLAYER_Y;
		player_speed <= PLAYER_SPEED_START;
		player_dir <= 1;
		bullet_active <= 0;
		bullet_x <= 0;
		bullet_y <= 0;
		spawn_period <= SPAWN_PERIOD_FRAMES;
		obj_valid <= 0;
		timer <= TIMER_START;
		score <= 0;
		timer_bcd <= 12'h018;
		score_bcd <= 12'h000;
		high_score_bcd <= 12'h000;
		rank2_bcd <= 12'h000;
		rank3_bcd <= 12'h000;
		result_recorded <= 0;
		skill_charge <= 0;
		combo_chain <= 0;
		code_step <= 0;
		style_event <= STYLE_NONE;
		style_timer <= 0;
		feedback_kind <= FEEDBACK_SCORE;
		feedback_negative <= 0;
		feedback_bcd <= 0;
		state <= S_TITLE;
		sector <= 1;
		reward_cursor <= 0;
		frame_cnt <= 0;
		spawn_cnt <= SPAWN_PERIOD_FRAMES;
		jump_phase <= 0;
		jump_armed <= 1;
		home_hold_count <= 0;
		btn_start_q <= 0;
		btn_left_q <= 0;
		btn_right_q <= 0;
		btn_jump_q <= 0;
		btn_fire_q <= 0;
		btn_skill_q <= 0;
	end else begin
		timer_bcd <= timer_bcd_next;
		score_bcd <= score_bcd_next;
		btn_start_q <= btn_start;
		btn_left_q <= btn_left;
		btn_right_q <= btn_right;
		btn_jump_q <= btn_jump;
		btn_fire_q <= btn_fire;
		btn_skill_q <= btn_skill;

		if (!btn_jump)
			jump_armed <= 1;
		else if (jump_start)
			jump_armed <= 0;

		if (state != S_PLAY || !btn_start)
			home_hold_count <= 0;
		else if (frame_tick && home_hold_count < FPS)
			home_hold_count <= home_hold_count + 1'b1;

		if (home_request || menu_return) begin
			state <= S_TITLE;
			reward_cursor <= 0;
			obj_valid <= 0;
			player_y <= `PLAYER_Y;
			bullet_active <= 0;
			jump_phase <= 0;
			home_hold_count <= 0;
			frame_cnt <= 0;
			spawn_cnt <= SPAWN_PERIOD_FRAMES;
			skill_charge <= 0;
			result_recorded <= 0;
			combo_chain <= 0;
			code_step <= 0;
			style_event <= STYLE_NONE;
			style_timer <= 0;
			jump_armed <= 1;
		end else if (start_new_run) begin
			boot_start_pending <= 0;
			player_x <= PLAYER_START_X;
			player_y <= `PLAYER_Y;
			player_speed <= PLAYER_SPEED_START;
			player_dir <= 1;
			bullet_active <= 0;
			spawn_period <= SPAWN_PERIOD_FRAMES;
			obj_valid <= 0;
			timer <= TIMER_START;
			score <= 0;
			skill_charge <= 0;
			combo_chain <= 0;
			code_step <= 0;
			state <= S_PLAY;
			sector <= 1;
			reward_cursor <= 0;
			frame_cnt <= 0;
			spawn_cnt <= SPAWN_PERIOD_FRAMES;
			jump_phase <= 0;
			jump_armed <= 1;
			home_hold_count <= 0;
			result_recorded <= 0;
			style_event <= STYLE_NONE;
			style_timer <= 0;
		end else begin
			case (state)
				S_TITLE: begin
					if (btn_left_rise || btn_right_rise)
						reward_cursor <= reward_cursor == 0 ? 1 : 0;
					if (action_rise && reward_cursor == 1)
						state <= S_BOARD;
				end

				S_BOARD: begin
					if (action_rise) begin
						state <= S_TITLE;
						reward_cursor <= 0;
					end
				end

			S_RESULT: begin
				// One shared BCD comparator inserts the run over three clocks.
				case (result_recorded)
					0: result_recorded <= 1;
					1: begin
						if (score_makes_rank) begin
							rank3_bcd <= rank2_bcd;
							rank2_bcd <= high_score_bcd;
							high_score_bcd <= score_bcd;
							result_recorded <= 4;
						end else begin
							result_recorded <= 2;
						end
					end
					2: begin
						if (score_makes_rank) begin
							rank3_bcd <= rank2_bcd;
							rank2_bcd <= score_bcd;
							result_recorded <= 4;
						end else begin
							result_recorded <= 3;
						end
					end
					3: begin
						if (score_makes_rank)
							rank3_bcd <= score_bcd;
						result_recorded <= 4;
					end
					default: result_recorded <= result_recorded;
				endcase
			end

				S_REWARD: begin
					if (reward_confirm) begin
						state <= S_PLAY;
						sector <= sector + 1'b1;
						reward_cursor <= 0;
						timer <= next_round_timer;
						player_x <= PLAYER_START_X;
						player_y <= `PLAYER_Y;
						player_dir <= 1;
						bullet_active <= 0;
						jump_phase <= 0;
						jump_armed <= 1;
						combo_chain <= 0;
						code_step <= 0;
						style_event <= STYLE_NONE;
						style_timer <= 0;
						obj_valid <= 0;
						frame_cnt <= 0;
						spawn_cnt <= SPAWN_PERIOD_FRAMES;
					end
				end

				S_PLAY: begin
					if (frame_tick) begin
						if (style_timer != 0)
							style_timer <= style_timer - 1'b1;
						else
							style_event <= STYLE_NONE;

						if (btn_left && !btn_right) begin
							if (can_left)
								player_x <= player_x - player_speed;
							else
								player_x <= 0;
							player_dir <= 0;
						end else if (btn_right && !btn_left) begin
							if (can_right)
								player_x <= player_x + player_speed;
							else
								player_x <= PLAYER_MAX_X;
							player_dir <= 1;
						end

						if (jump_start) begin
							player_y <= `PLAYER_Y - 8;
							jump_phase <= 1;
						end else if (jump_phase != 0) begin
							if (jump_phase < 9 && btn_jump) begin
								player_y <= player_y - 8;
								jump_phase <= jump_phase + 1'b1;
							end else if (jump_phase < 9) begin
								player_y <= player_y - 4;
								jump_phase <= 9;
							end else if (jump_phase < 13) begin
								player_y <= player_y - 4;
								jump_phase <= jump_phase + 1'b1;
							end else if (jump_phase < 17) begin
								player_y <= player_y + 4;
								jump_phase <= jump_phase + 1'b1;
							end else if (player_y + 8 >= `PLAYER_Y || jump_phase == 31) begin
								player_y <= `PLAYER_Y;
								jump_phase <= 0;
							end else begin
								player_y <= player_y + 8;
								jump_phase <= jump_phase + 1'b1;
							end
						end

						if (bullet_active) begin
							if (bullet_y <= BULLET_SPEED)
								bullet_active <= 0;
							else
								bullet_y <= bullet_y - BULLET_SPEED;
						end
						if (bullet_hit_valid && !skill_on && !fever_on && sector != 4)
							bullet_active <= 0;

						if (bullet_hit_valid || hit_valid) begin
							score <= next_score;
							timer <= next_timer;
							skill_charge <= next_charge;
							combo_chain <= next_combo;
							code_step <= next_code;
							style_event <= STYLE_NONE;
							style_timer <= 30;
							feedback_kind <= feedback_kind_next;
							feedback_negative <= feedback_negative_next;
							feedback_bcd <= feedback_bcd_next;
						end
						if (ground_valid &&
							(!hit_valid || ground_idx != hit_idx) &&
							obj_type[ground_idx] <= TYPE_COIN_5)
							combo_chain <= 0;

						if (counter_hit) begin
							style_event <= STYLE_COUNTER;
							style_timer <= 30;
						end else if (stomp_hit) begin
							style_event <= STYLE_BOUNCE;
							style_timer <= 30;
							player_y <= player_y > 16 ? player_y - 16 : 0;
							jump_phase <= 9;
						end else if (apex_hit) begin
							style_event <= STYLE_APEX;
							style_timer <= 30;
						end

						for (i = 0; i < MAX_OBJ; i = i + 1) begin
							if (obj_valid[i])
								obj_ypos[i] <= obj_ypos[i] + fall_step;

							if (remove_valid && i == remove_idx)
								obj_valid[i] <= 0;

							if (spawn_pop && i == spawn_idx) begin
								obj_valid[i] <= 1;
								obj_lane[i] <= spawn_lane;
								obj_xoff[i] <= spawn_xoff;
								obj_type[i] <= spawn_type;
								obj_ypos[i] <= 0;
							end
						end

						if (spawn_pop)
							spawn_cnt <= spawn_period - (skill_on ? 8 : 1);
						else if (spawn_cnt != 0)
							spawn_cnt <= spawn_cnt - 1;

						if (timer_tick) begin
							frame_cnt <= 0;
							if (next_timer > 1) begin
								timer <= next_timer - 1;
							end else begin
								timer <= 0;
								obj_valid <= 0;
								player_y <= `PLAYER_Y;
								bullet_active <= 0;
								jump_phase <= 0;
								combo_chain <= 0;
								code_step <= 0;
								style_event <= STYLE_NONE;
								style_timer <= 0;
								reward_cursor <= 0;
								if (sector < 4) begin
									state <= S_REWARD;
								end else begin
									state <= S_RESULT;
								end
							end
						end else begin
							frame_cnt <= frame_cnt + 1;
						end
					end
				end

				default: state <= S_TITLE;
			endcase
		end

		if (state == S_PLAY && btn_fire_rise && !bullet_active && !home_request &&
			!(frame_tick && timer_tick && next_timer <= 1)) begin
			bullet_active <= 1;
			bullet_x <= player_x + 29;
			bullet_y <= player_y > BULLET_H ? player_y - BULLET_H : 0;
		end

		if (SKILL_ENABLE && skill_start)
			skill_charge <= 0;
	end
end
endmodule
