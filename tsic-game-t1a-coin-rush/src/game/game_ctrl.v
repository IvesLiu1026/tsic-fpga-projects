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
	parameter PLAYER_HIT_TOP_PAD = 16,
	parameter PLAYER_START_X = 288,
	parameter PLAYER_SPEED_START = 8,
	parameter TIMER_START = 90,
	parameter FPS = 60,
	parameter SKILL_CHARGE_MAX = 5,
	parameter SKILL_ENABLE = 0,
	parameter SKILL_DURATION = 0,
	parameter STAR_SPEED_BOOST = 4,
	parameter [7:0] STAR_DURATION = 8,
	parameter [1:0] HEALTH_START = 3,
	parameter [7:0] HURT_COOLDOWN_FRAMES = 90,
	parameter OBSTACLE_SPEED = 3,
	parameter OBSTACLE_START_X = 96,
	parameter OBSTACLE_MIN_X = 32,
	parameter OBSTACLE_MAX_X = 560
) (
	input clk,
	input resetn,
	input frame_tick,

	input btn_left,
	input btn_right,
	input btn_start,
	input btn_skill,

	output reg [9:0] player_x,
	output reg [5:0] player_speed,
	output reg player_dir,
	output player_hurt,

	output reg [MAX_OBJ              -1:0] obj_valid_bus,
	output reg [MAX_OBJ*LANE_BITS    -1:0] obj_lane_bus,
	output reg [MAX_OBJ*XOFF_BITS    -1:0] obj_xoff_bus,
	output reg [MAX_OBJ*OBJ_Y_BITS   -1:0] obj_ypos_bus,
	output reg [MAX_OBJ*OBJ_TYPE_BITS-1:0] obj_type_bus,

	output reg [9:0] obstacle_x,
	output reg obstacle_dir,
	output reg [1:0] health,

	output reg [7:0] timer,
	output reg [9:0] score,
	output reg [11:0] timer_bcd,
	output reg [11:0] score_bcd,
	output reg [11:0] high_score_bcd,
	output reg [2:0] skill_charge,
	output [7:0] skill_timer,
	output skill_on,
	output game_over,
	output reg game_over_reason
);
localparam [1:0] S_PLAY = 2'd1;
localparam [1:0] S_OVER = 2'd2;

localparam [2:0] TYPE_COIN_1 = 3'd0;
localparam [2:0] TYPE_COIN_3 = 3'd1;
localparam [2:0] TYPE_COIN_5 = 3'd2;
localparam [2:0] TYPE_BOMB_SMALL = 3'd3;
localparam [2:0] TYPE_BOMB_LARGE = 3'd4;
localparam [2:0] TYPE_STAR = 3'd7;

localparam [9:0] SCREEN_W = 10'd640;
localparam [9:0] OBJ_GROUND_Y = `UI_TOP - `OBJ_H;
localparam [9:0] PLAYER_MAX_X = SCREEN_W - `PLAYER_W;

reg [LANE_BITS    -1:0] obj_lane [0:MAX_OBJ-1];
reg [XOFF_BITS    -1:0] obj_xoff [0:MAX_OBJ-1];
reg [OBJ_TYPE_BITS-1:0] obj_type [0:MAX_OBJ-1];
reg [OBJ_Y_BITS   -1:0] obj_ypos [0:MAX_OBJ-1];
reg [4:0] obj_count;
reg [1:0] state;

reg [9:0] high_score;
reg [7:0] frame_cnt;
reg [7:0] spawn_cnt;
reg [7:0] spawn_period;
reg [7:0] star_timer;
reg [7:0] hurt_timer;
reg btn_start_q;

wire btn_start_rise = btn_start && !btn_start_q;
wire game_step = frame_tick && state == S_PLAY;
wire timer_tick = frame_cnt == FPS - 1;
wire sec_tick = game_step && timer_tick;
wire [5:0] effective_player_speed = skill_on ?
	PLAYER_SPEED_START + STAR_SPEED_BOOST : PLAYER_SPEED_START;
wire can_left = player_x >= effective_player_speed;
wire can_right = player_x + effective_player_speed <= PLAYER_MAX_X;

assign skill_on = star_timer != 0;
assign skill_timer = star_timer;
assign player_hurt = hurt_timer != 0 && hurt_timer[3];
assign game_over = state == S_OVER;

// btn_skill and the legacy skill parameters remain in the interface so this
// project can still open in the original teaching scaffold. Star pickup now
// owns the complete power-up lifecycle; no manual charge/button step is used.
wire unused_legacy_skill = btn_skill ^ (SKILL_ENABLE != 0) ^
	(SKILL_DURATION != 0) ^ (SKILL_CHARGE_MAX != 0);

wire [10:0] spawn_data;
wire spawn_fifo_empty;
wire obj_has_room = obj_count < MAX_OBJ;
wire remove_valid;
wire spawn_pop = game_step && spawn_cnt == 0 && !spawn_fifo_empty &&
	(obj_has_room || remove_valid);

spawn_queue u_spawn_queue (
	.clk(clk),
	.resetn(resetn),
	.enable(state == S_PLAY),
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

function [9:0] obj_x;
	input [LANE_BITS-1:0] lane;
	input [XOFF_BITS-1:0] xoff;
	begin
		obj_x = `GAME_X0 + ({6'd0, lane} << 5) + {6'd0, xoff};
	end
endfunction

integer hit_i;
reg hit_valid;
reg [4:0] hit_idx;
reg [OBJ_TYPE_BITS-1:0] hit_type;
reg [9:0] hit_obj_x;
wire [10:0] hit_player_l = player_x;
wire [10:0] hit_player_r = player_x + `PLAYER_W;
wire [10:0] hit_player_t = `PLAYER_Y + PLAYER_HIT_TOP_PAD;
wire [10:0] hit_player_b = `PLAYER_Y + `PLAYER_H;

always @(*) begin
	hit_valid = 1'b0;
	hit_idx = 5'd0;
	hit_type = TYPE_COIN_1;
	hit_obj_x = 10'd0;

	for (hit_i = 0; hit_i < MAX_OBJ; hit_i = hit_i + 1) begin
		hit_obj_x = obj_x(obj_lane[hit_i], obj_xoff[hit_i]);
		if (!hit_valid && hit_i < obj_count &&
			hit_player_l < hit_obj_x + `OBJ_W &&
			hit_player_r > hit_obj_x &&
			hit_player_t < obj_ypos[hit_i] + `OBJ_H &&
			hit_player_b > obj_ypos[hit_i]) begin
			hit_valid = 1'b1;
			hit_idx = hit_i[4:0];
			hit_type = obj_type[hit_i];
		end
	end
end

wire ground_valid = obj_count != 0 && obj_ypos[0] >= OBJ_GROUND_Y;
assign remove_valid = hit_valid || ground_valid;
wire [4:0] remove_idx = hit_valid ? hit_idx : 5'd0;

wire hit_star = hit_valid && hit_type == TYPE_STAR;
wire hit_small_bomb = hit_valid && hit_type == TYPE_BOMB_SMALL;
wire hit_large_bomb = hit_valid && hit_type == TYPE_BOMB_LARGE;
wire star_protects_now = skill_on || hit_star;
wire obstacle_overlap =
	player_x < obstacle_x + `OBSTACLE_W &&
	player_x + `PLAYER_W > obstacle_x;
wire falling_bomb_damage = game_step && (hit_small_bomb || hit_large_bomb) &&
	!star_protects_now && hurt_timer == 0;
wire obstacle_damage = game_step && obstacle_overlap &&
	!star_protects_now && hurt_timer == 0;
wire hazard_hit = falling_bomb_damage || obstacle_damage;
wire [1:0] hazard_damage = falling_bomb_damage && hit_large_bomb ? 2'd2 : 2'd1;

reg [9:0] next_score;
reg [10:0] score_sum;
always @(*) begin
	next_score = score;
	score_sum = score;
	if (hit_valid) begin
		case (hit_type)
			TYPE_COIN_1: score_sum = score + 11'd1;
			TYPE_COIN_3: score_sum = score + 11'd3;
			TYPE_COIN_5: score_sum = score + 11'd5;
			default: score_sum = score;
		endcase
		if (score_sum > 11'd999)
			next_score = 10'd999;
		else
			next_score = score_sum[9:0];
	end
end

reg [1:0] next_health;
always @(*) begin
	next_health = health;
	if (hazard_hit) begin
		if (health <= hazard_damage)
			next_health = 2'd0;
		else
			next_health = health - hazard_damage;
	end
end

wire health_ending = hazard_hit && next_health == 0;
wire time_ending = sec_tick && timer <= 1;
wire game_ending = health_ending || time_ending;
wire [9:0] final_score = hit_valid ? next_score : score;
wire new_high_score = final_score > high_score;

wire [11:0] timer_bcd_comb;
wire [11:0] score_bcd_comb;
wire [11:0] high_score_bcd_comb;

bin2bcd #(.BIN_BITS(8)) u_timer_bcd (
	.bin(timer),
	.bcd(timer_bcd_comb)
);

bin2bcd #(.BIN_BITS(10)) u_score_bcd (
	.bin(score),
	.bcd(score_bcd_comb)
);

bin2bcd #(.BIN_BITS(10)) u_high_score_bcd (
	.bin(high_score),
	.bcd(high_score_bcd_comb)
);

integer pack_i;
always @(*) begin
	obj_valid_bus = 0;
	obj_lane_bus = 0;
	obj_xoff_bus = 0;
	obj_ypos_bus = 0;
	obj_type_bus = 0;

	for (pack_i = 0; pack_i < MAX_OBJ; pack_i = pack_i + 1) begin
		if (pack_i < obj_count) begin
			obj_valid_bus[pack_i] = 1'b1;
			obj_lane_bus[pack_i*LANE_BITS +: LANE_BITS] = obj_lane[pack_i];
			obj_xoff_bus[pack_i*XOFF_BITS +: XOFF_BITS] = obj_xoff[pack_i];
			obj_ypos_bus[pack_i*OBJ_Y_BITS +: OBJ_Y_BITS] = obj_ypos[pack_i];
			obj_type_bus[pack_i*OBJ_TYPE_BITS +: OBJ_TYPE_BITS] = obj_type[pack_i];
		end
	end
end

integer i;
always @(posedge clk) begin
	if (!resetn) begin
		player_x <= PLAYER_START_X;
		player_speed <= PLAYER_SPEED_START;
		player_dir <= 1'b1;
		obstacle_x <= OBSTACLE_START_X;
		obstacle_dir <= 1'b1;
		health <= HEALTH_START;
		timer <= TIMER_START;
		score <= 10'd0;
		high_score <= 10'd0;
		timer_bcd <= 12'h090;
		score_bcd <= 12'h000;
		high_score_bcd <= 12'h000;
		skill_charge <= 3'd0;
		state <= S_PLAY;
		game_over_reason <= 1'b0;
		frame_cnt <= 8'd0;
		spawn_period <= SPAWN_PERIOD_FRAMES;
		spawn_cnt <= SPAWN_PERIOD_FRAMES;
		star_timer <= 8'd0;
		hurt_timer <= 8'd0;
		btn_start_q <= 1'b0;
		obj_count <= 5'd0;

		for (i = 0; i < MAX_OBJ; i = i + 1) begin
			obj_lane[i] <= 0;
			obj_xoff[i] <= 0;
			obj_ypos[i] <= 0;
			obj_type[i] <= 0;
		end
	end else begin
		// Register BCD at the pixel clock. This intentionally adds one harmless
		// display cycle and breaks the original collision -> double-dabble ->
		// font-ROM timing path.
		timer_bcd <= timer_bcd_comb;
		score_bcd <= score_bcd_comb;
		high_score_bcd <= high_score_bcd_comb;
		btn_start_q <= btn_start;

		if (btn_start_rise) begin
			player_x <= PLAYER_START_X;
			player_speed <= PLAYER_SPEED_START;
			player_dir <= 1'b1;
			obstacle_x <= OBSTACLE_START_X;
			obstacle_dir <= 1'b1;
			health <= HEALTH_START;
			timer <= TIMER_START;
			score <= 10'd0;
			skill_charge <= 3'd0;
			state <= S_PLAY;
			game_over_reason <= 1'b0;
			frame_cnt <= 8'd0;
			spawn_period <= SPAWN_PERIOD_FRAMES;
			spawn_cnt <= SPAWN_PERIOD_FRAMES;
			star_timer <= 8'd0;
			hurt_timer <= 8'd0;
			obj_count <= 5'd0;

			for (i = 0; i < MAX_OBJ; i = i + 1) begin
				obj_lane[i] <= 0;
				obj_xoff[i] <= 0;
				obj_ypos[i] <= 0;
				obj_type[i] <= 0;
			end
		end else if (game_step) begin
			player_speed <= effective_player_speed;

			if (btn_left && !btn_right) begin
				player_x <= can_left ? player_x - effective_player_speed : 10'd0;
				player_dir <= 1'b0;
			end else if (btn_right && !btn_left) begin
				player_x <= can_right ? player_x + effective_player_speed : PLAYER_MAX_X;
				player_dir <= 1'b1;
			end

			if (obstacle_dir) begin
				if (obstacle_x + OBSTACLE_SPEED >= OBSTACLE_MAX_X) begin
					obstacle_x <= OBSTACLE_MAX_X;
					obstacle_dir <= 1'b0;
				end else begin
					obstacle_x <= obstacle_x + OBSTACLE_SPEED;
				end
			end else begin
				if (obstacle_x <= OBSTACLE_MIN_X + OBSTACLE_SPEED) begin
					obstacle_x <= OBSTACLE_MIN_X;
					obstacle_dir <= 1'b1;
				end else begin
					obstacle_x <= obstacle_x - OBSTACLE_SPEED;
				end
			end

			if (hit_valid)
				score <= next_score;

			if (hazard_hit) begin
				health <= next_health;
				hurt_timer <= HURT_COOLDOWN_FRAMES;
			end else if (hurt_timer != 0) begin
				hurt_timer <= hurt_timer - 1'b1;
			end

			if (hit_star)
				star_timer <= STAR_DURATION;
			else if (sec_tick && star_timer != 0)
				star_timer <= star_timer - 1'b1;

			if (remove_valid) begin
				for (i = 0; i < MAX_OBJ-1; i = i + 1) begin
					if (i < obj_count - 1) begin
						if (i < remove_idx) begin
							obj_ypos[i] <= obj_ypos[i] + FALL_SPEED;
						end else begin
							obj_lane[i] <= obj_lane[i+1];
							obj_xoff[i] <= obj_xoff[i+1];
							obj_type[i] <= obj_type[i+1];
							obj_ypos[i] <= obj_ypos[i+1] + FALL_SPEED;
						end
					end
				end

				if (spawn_pop) begin
					obj_lane[obj_count-1] <= spawn_lane;
					obj_xoff[obj_count-1] <= spawn_xoff;
					obj_type[obj_count-1] <= spawn_type;
					obj_ypos[obj_count-1] <= 0;
				end else begin
					obj_count <= obj_count - 1'b1;
				end
			end else begin
				for (i = 0; i < MAX_OBJ; i = i + 1) begin
					if (i < obj_count)
						obj_ypos[i] <= obj_ypos[i] + FALL_SPEED;
				end

				if (spawn_pop) begin
					obj_lane[obj_count] <= spawn_lane;
					obj_xoff[obj_count] <= spawn_xoff;
					obj_type[obj_count] <= spawn_type;
					obj_ypos[obj_count] <= 0;
					obj_count <= obj_count + 1'b1;
				end
			end

			if (spawn_pop)
				spawn_cnt <= spawn_period - 1'b1;
			else if (spawn_cnt != 0)
				spawn_cnt <= spawn_cnt - 1'b1;

			if (timer_tick) begin
				frame_cnt <= 8'd0;
				if (timer > 1)
					timer <= timer - 1'b1;
				else
					timer <= 8'd0;
			end else begin
				frame_cnt <= frame_cnt + 1'b1;
			end

			if (game_ending) begin
				state <= S_OVER;
				game_over_reason <= health_ending;
				if (new_high_score)
					high_score <= final_score;
			end
		end
	end
end

endmodule
