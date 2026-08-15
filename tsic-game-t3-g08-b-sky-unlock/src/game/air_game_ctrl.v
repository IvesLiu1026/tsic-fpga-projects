`timescale 1ns / 1ps
`include "game/game_defs.vh"

module air_game_ctrl #(
	parameter MAX_ENEMY = 6,
	parameter MAX_PSHOT = 4,
	parameter MAX_ESHOT = 4,
	parameter FPS = 60,
	parameter PLAYER_SPEED = 4,
	parameter ENEMY_SPEED = 2,
	parameter PSHOT_SPEED = 8,
	parameter ESHOT_SPEED = 4,
	parameter DAMAGE_IFRAMES = 60,
	parameter FIRE_PERIOD = 8,
	parameter ENEMY_SPAWN_FIRST = 30,
	parameter ENEMY_SPAWN_PERIOD = 45,
	parameter ENEMY_FIRE_FIRST = 120,
	parameter ENEMY_FIRE_PERIOD = 90,
	parameter UNLOCK_FIRST = 180,
	parameter UNLOCK_RETRY = 120
) (
	input wire clk,
	input wire resetn,
	input wire frame_tick,

	input wire btn_left,
	input wire btn_right,
	input wire btn_up,
	input wire btn_down,
	input wire btn_fire,
	input wire btn_start,

	output reg [9:0] player_x,
	output reg [9:0] player_y,
	output reg [1:0] player_hp,
	output reg shoot_unlocked,
	output wire player_flash,

	output reg [MAX_ENEMY-1:0] enemy_valid_bus,
	output reg [MAX_ENEMY*10-1:0] enemy_x_bus,
	output reg [MAX_ENEMY*10-1:0] enemy_y_bus,

	output reg [MAX_PSHOT-1:0] pshot_valid_bus,
	output reg [MAX_PSHOT*10-1:0] pshot_x_bus,
	output reg [MAX_PSHOT*10-1:0] pshot_y_bus,

	output reg [MAX_ESHOT-1:0] eshot_valid_bus,
	output reg [MAX_ESHOT*10-1:0] eshot_x_bus,
	output reg [MAX_ESHOT*10-1:0] eshot_y_bus,

	output reg pickup_valid,
	output reg [9:0] pickup_x,
	output reg [9:0] pickup_y,

	output reg [9:0] score,
	output reg [11:0] score_bcd,
	output reg [11:0] high_score_bcd,
	output reg [11:0] survival_bcd,
	output wire game_over
);

localparam S_PLAY = 1'b0;
localparam S_OVER = 1'b1;
localparam ENEMY_IDX_BITS = MAX_ENEMY <= 1 ? 1 : $clog2(MAX_ENEMY);
localparam PSHOT_IDX_BITS = MAX_PSHOT <= 1 ? 1 : $clog2(MAX_PSHOT);
localparam ESHOT_IDX_BITS = MAX_ESHOT <= 1 ? 1 : $clog2(MAX_ESHOT);
localparam [9:0] PLAYER_MAX_X = `PLAY_X1 - `PLAYER_W;
localparam [9:0] PLAYER_MAX_Y = `PLAY_Y1 - `PLAYER_H;
localparam [9:0] PLAYER_HIT_W = `PLAYER_W - 10'd8;
localparam [9:0] PLAYER_HIT_H = `PLAYER_H - 10'd8;

reg state;
reg btn_start_q;
reg [7:0] damage_timer;
reg [7:0] fire_cooldown;
reg [7:0] enemy_spawn_cnt;
reg [7:0] enemy_fire_cnt;
reg [15:0] unlock_wait;
reg [15:0] game_frame;
reg [7:0] second_frame_cnt;
reg [ENEMY_IDX_BITS-1:0] enemy_fire_cursor;

reg enemy_valid [0:MAX_ENEMY-1];
reg [9:0] enemy_x [0:MAX_ENEMY-1];
reg [9:0] enemy_y [0:MAX_ENEMY-1];

reg pshot_valid [0:MAX_PSHOT-1];
reg [9:0] pshot_x [0:MAX_PSHOT-1];
reg [9:0] pshot_y [0:MAX_PSHOT-1];

reg eshot_valid [0:MAX_ESHOT-1];
reg [9:0] eshot_x [0:MAX_ESHOT-1];
reg [9:0] eshot_y [0:MAX_ESHOT-1];

// Restart is a frame-domain event and is legal only after GAME OVER.  ACTION
// is shared with fire in the three-button top, so an unconditional start edge
// here would reset the round whenever the player tried to shoot.
wire btn_start_rise =
	frame_tick && state == S_OVER && btn_start && !btn_start_q;
assign game_over = state == S_OVER;
assign player_flash = damage_timer != 0 && game_frame[2];

wire [31:0] spawn_rnd;
wire [3:0] spawn_lane = spawn_rnd[3:0];
wire [5:0] spawn_offset = spawn_rnd[9:4];
wire spawn_candidate_valid = spawn_lane < 10;
wire [10:0] spawn_x_wide = ({7'd0, spawn_lane} << 6) + {5'd0, spawn_offset};
wire [9:0] spawn_x_candidate =
	spawn_x_wide > (`PLAY_X1 - `ENEMY_W) ?
	(`PLAY_X1 - `ENEMY_W) : spawn_x_wide[9:0];
wire [9:0] pickup_x_candidate =
	spawn_x_wide > (`PLAY_X1 - `PICKUP_W) ?
	(`PLAY_X1 - `PICKUP_W) : spawn_x_wide[9:0];

lfsr32 #(
	.SEED(32'h38B2_2026)
) u_spawn_lfsr (
	.clk(clk),
	.resetn(resetn),
	.en(frame_tick && state == S_PLAY),
	.rnd(spawn_rnd)
);

integer free_enemy_i;
reg free_enemy_valid;
reg [ENEMY_IDX_BITS-1:0] free_enemy_idx;
always @(*) begin
	free_enemy_valid = 0;
	free_enemy_idx = 0;
	for (free_enemy_i = 0; free_enemy_i < MAX_ENEMY; free_enemy_i = free_enemy_i + 1) begin
		if (!free_enemy_valid && !enemy_valid[free_enemy_i]) begin
			free_enemy_valid = 1;
			free_enemy_idx = free_enemy_i[ENEMY_IDX_BITS-1:0];
		end
	end
end

integer free_pshot_i;
reg free_pshot_valid;
reg [PSHOT_IDX_BITS-1:0] free_pshot_idx;
always @(*) begin
	free_pshot_valid = 0;
	free_pshot_idx = 0;
	for (free_pshot_i = 0; free_pshot_i < MAX_PSHOT; free_pshot_i = free_pshot_i + 1) begin
		if (!free_pshot_valid && !pshot_valid[free_pshot_i]) begin
			free_pshot_valid = 1;
			free_pshot_idx = free_pshot_i[PSHOT_IDX_BITS-1:0];
		end
	end
end

integer free_eshot_i;
reg free_eshot_valid;
reg [ESHOT_IDX_BITS-1:0] free_eshot_idx;
always @(*) begin
	free_eshot_valid = 0;
	free_eshot_idx = 0;
	for (free_eshot_i = 0; free_eshot_i < MAX_ESHOT; free_eshot_i = free_eshot_i + 1) begin
		if (!free_eshot_valid && !eshot_valid[free_eshot_i]) begin
			free_eshot_valid = 1;
			free_eshot_idx = free_eshot_i[ESHOT_IDX_BITS-1:0];
		end
	end
end

function rect_overlap;
	input [9:0] ax;
	input [9:0] ay;
	input [9:0] aw;
	input [9:0] ah;
	input [9:0] bx;
	input [9:0] by;
	input [9:0] bw;
	input [9:0] bh;
	begin
		rect_overlap =
			ax < bx + bw &&
			ax + aw > bx &&
			ay < by + bh &&
			ay + ah > by;
	end
endfunction

reg [ENEMY_IDX_BITS-1:0] scan_enemy_idx;
reg [PSHOT_IDX_BITS-1:0] scan_pshot_idx;
reg [ESHOT_IDX_BITS-1:0] scan_eshot_idx;
reg player_enemy_event;
reg [ENEMY_IDX_BITS-1:0] player_enemy_idx;
reg player_eshot_event;
reg [ESHOT_IDX_BITS-1:0] player_eshot_idx;
reg pickup_event;
reg pshot_enemy_event;
reg [PSHOT_IDX_BITS-1:0] hit_pshot_idx;
reg [ENEMY_IDX_BITS-1:0] hit_enemy_idx;

wire [9:0] scan_player_x = player_x + 10'd4;
wire [9:0] scan_player_y = player_y + 10'd4;

always @(posedge clk) begin
	if (!resetn) begin
		scan_enemy_idx <= 0;
		scan_pshot_idx <= 0;
		scan_eshot_idx <= 0;
		player_enemy_event <= 0;
		player_enemy_idx <= 0;
		player_eshot_event <= 0;
		player_eshot_idx <= 0;
		pickup_event <= 0;
		pshot_enemy_event <= 0;
		hit_pshot_idx <= 0;
		hit_enemy_idx <= 0;
	end else if (frame_tick || state != S_PLAY) begin
		scan_enemy_idx <= 0;
		scan_pshot_idx <= 0;
		scan_eshot_idx <= 0;
		player_enemy_event <= 0;
		player_eshot_event <= 0;
		pickup_event <= 0;
		pshot_enemy_event <= 0;
	end else begin
		if (scan_enemy_idx == MAX_ENEMY - 1) begin
			scan_enemy_idx <= 0;
			if (scan_pshot_idx == MAX_PSHOT - 1)
				scan_pshot_idx <= 0;
			else
				scan_pshot_idx <= scan_pshot_idx + 1'b1;
		end else begin
			scan_enemy_idx <= scan_enemy_idx + 1'b1;
		end

		if (scan_eshot_idx == MAX_ESHOT - 1)
			scan_eshot_idx <= 0;
		else
			scan_eshot_idx <= scan_eshot_idx + 1'b1;

		if (!player_enemy_event && enemy_valid[scan_enemy_idx] &&
			rect_overlap(
				scan_player_x, scan_player_y, PLAYER_HIT_W, PLAYER_HIT_H,
				enemy_x[scan_enemy_idx], enemy_y[scan_enemy_idx],
				`ENEMY_W, `ENEMY_H
			)) begin
			player_enemy_event <= 1;
			player_enemy_idx <= scan_enemy_idx;
		end

		if (!player_eshot_event && eshot_valid[scan_eshot_idx] &&
			rect_overlap(
				scan_player_x, scan_player_y, PLAYER_HIT_W, PLAYER_HIT_H,
				eshot_x[scan_eshot_idx], eshot_y[scan_eshot_idx],
				`ENEMY_SHOT_W, `ENEMY_SHOT_H
			)) begin
			player_eshot_event <= 1;
			player_eshot_idx <= scan_eshot_idx;
		end

		if (!pickup_event && pickup_valid &&
			rect_overlap(
				scan_player_x, scan_player_y, PLAYER_HIT_W, PLAYER_HIT_H,
				pickup_x, pickup_y, `PICKUP_W, `PICKUP_H
			))
			pickup_event <= 1;

		if (!pshot_enemy_event &&
			pshot_valid[scan_pshot_idx] &&
			enemy_valid[scan_enemy_idx] &&
			rect_overlap(
				pshot_x[scan_pshot_idx], pshot_y[scan_pshot_idx],
				`PLAYER_SHOT_W, `PLAYER_SHOT_H,
				enemy_x[scan_enemy_idx], enemy_y[scan_enemy_idx],
				`ENEMY_W, `ENEMY_H
			)) begin
			pshot_enemy_event <= 1;
			hit_pshot_idx <= scan_pshot_idx;
			hit_enemy_idx <= scan_enemy_idx;
		end
	end
end

wire hazard_event = player_eshot_event || player_enemy_event;
wire take_damage = hazard_event && damage_timer == 0;
wire take_enemy_collision = !player_eshot_event && player_enemy_event;
wire take_pickup = !hazard_event && pickup_event && !shoot_unlocked;
wire take_kill = !hazard_event && !take_pickup && pshot_enemy_event;
wire launch_pshot =
	shoot_unlocked && btn_fire && fire_cooldown == 0 && free_pshot_valid;
wire launch_eshot =
	enemy_fire_cnt == 0 &&
	free_eshot_valid &&
	enemy_valid[enemy_fire_cursor] &&
	!(take_kill && hit_enemy_idx == enemy_fire_cursor) &&
	!(take_enemy_collision && player_enemy_idx == enemy_fire_cursor);

// These counters are already displayed as decimal digits.  Maintaining packed
// BCD directly removes a long binary-to-BCD combinational path from the pixel
// renderer and gives the 25.2 MHz video pipeline more timing margin.
function [11:0] bcd_increment;
	input [11:0] value;
	begin
		if (value >= 12'h999) begin
			bcd_increment = 12'h999;
		end else if (value[3:0] < 9) begin
			bcd_increment = {value[11:4], value[3:0] + 1'b1};
		end else if (value[7:4] < 9) begin
			bcd_increment = {
				value[11:8], value[7:4] + 1'b1, 4'h0
			};
		end else begin
			bcd_increment = {value[11:8] + 1'b1, 8'h00};
		end
	end
endfunction

function [11:0] bcd_add_ten;
	input [11:0] value;
	begin
		if (value >= 12'h990) begin
			bcd_add_ten = 12'h999;
		end else if (value[7:4] < 9) begin
			bcd_add_ten = {
				value[11:8], value[7:4] + 1'b1, value[3:0]
			};
		end else begin
			bcd_add_ten = {
				value[11:8] + 1'b1, 4'h0, value[3:0]
			};
		end
	end
endfunction

integer pack_i;
always @(*) begin
	enemy_valid_bus = 0;
	enemy_x_bus = 0;
	enemy_y_bus = 0;
	for (pack_i = 0; pack_i < MAX_ENEMY; pack_i = pack_i + 1) begin
		enemy_valid_bus[pack_i] = enemy_valid[pack_i];
		enemy_x_bus[pack_i*10 +: 10] = enemy_x[pack_i];
		enemy_y_bus[pack_i*10 +: 10] = enemy_y[pack_i];
	end

	pshot_valid_bus = 0;
	pshot_x_bus = 0;
	pshot_y_bus = 0;
	for (pack_i = 0; pack_i < MAX_PSHOT; pack_i = pack_i + 1) begin
		pshot_valid_bus[pack_i] = pshot_valid[pack_i];
		pshot_x_bus[pack_i*10 +: 10] = pshot_x[pack_i];
		pshot_y_bus[pack_i*10 +: 10] = pshot_y[pack_i];
	end

	eshot_valid_bus = 0;
	eshot_x_bus = 0;
	eshot_y_bus = 0;
	for (pack_i = 0; pack_i < MAX_ESHOT; pack_i = pack_i + 1) begin
		eshot_valid_bus[pack_i] = eshot_valid[pack_i];
		eshot_x_bus[pack_i*10 +: 10] = eshot_x[pack_i];
		eshot_y_bus[pack_i*10 +: 10] = eshot_y[pack_i];
	end
end

integer i;
always @(posedge clk) begin
	if (!resetn) begin
		state <= S_PLAY;
		btn_start_q <= 0;
		player_x <= `PLAYER_START_X;
		player_y <= `PLAYER_START_Y;
		player_hp <= 3;
		shoot_unlocked <= 0;
		damage_timer <= 0;
		fire_cooldown <= 0;
		enemy_spawn_cnt <= ENEMY_SPAWN_FIRST;
		enemy_fire_cnt <= ENEMY_FIRE_FIRST;
		enemy_fire_cursor <= 0;
		unlock_wait <= UNLOCK_FIRST;
		game_frame <= 0;
		second_frame_cnt <= 0;
		survival_bcd <= 0;
		pickup_valid <= 0;
		pickup_x <= 0;
		pickup_y <= 0;
		score <= 0;
		score_bcd <= 0;
		high_score_bcd <= 0;

		for (i = 0; i < MAX_ENEMY; i = i + 1) begin
			enemy_valid[i] <= 0;
			enemy_x[i] <= 0;
			enemy_y[i] <= 0;
		end
		for (i = 0; i < MAX_PSHOT; i = i + 1) begin
			pshot_valid[i] <= 0;
			pshot_x[i] <= 0;
			pshot_y[i] <= 0;
		end
		for (i = 0; i < MAX_ESHOT; i = i + 1) begin
			eshot_valid[i] <= 0;
			eshot_x[i] <= 0;
			eshot_y[i] <= 0;
		end
		end else begin
			if (frame_tick)
				btn_start_q <= btn_start;

		if (btn_start_rise) begin
			state <= S_PLAY;
			player_x <= `PLAYER_START_X;
			player_y <= `PLAYER_START_Y;
			player_hp <= 3;
			shoot_unlocked <= 0;
			damage_timer <= 0;
			fire_cooldown <= 0;
			enemy_spawn_cnt <= ENEMY_SPAWN_FIRST;
			enemy_fire_cnt <= ENEMY_FIRE_FIRST;
			enemy_fire_cursor <= 0;
			unlock_wait <= UNLOCK_FIRST;
			game_frame <= 0;
			second_frame_cnt <= 0;
			survival_bcd <= 0;
			pickup_valid <= 0;
			pickup_x <= 0;
			pickup_y <= 0;
			score <= 0;
			score_bcd <= 0;

			for (i = 0; i < MAX_ENEMY; i = i + 1) begin
				enemy_valid[i] <= 0;
				enemy_x[i] <= 0;
				enemy_y[i] <= 0;
			end
			for (i = 0; i < MAX_PSHOT; i = i + 1) begin
				pshot_valid[i] <= 0;
				pshot_x[i] <= 0;
				pshot_y[i] <= 0;
			end
			for (i = 0; i < MAX_ESHOT; i = i + 1) begin
				eshot_valid[i] <= 0;
				eshot_x[i] <= 0;
				eshot_y[i] <= 0;
			end
		end else if (frame_tick && state == S_PLAY) begin
			if (game_frame != 16'hffff)
				game_frame <= game_frame + 1'b1;

			if (second_frame_cnt == FPS - 1) begin
				second_frame_cnt <= 0;
				if (survival_bcd < 12'h999)
					survival_bcd <= bcd_increment(survival_bcd);
			end else begin
				second_frame_cnt <= second_frame_cnt + 1'b1;
			end

			if (btn_left && !btn_right) begin
				if (player_x >= PLAYER_SPEED)
					player_x <= player_x - PLAYER_SPEED;
				else
					player_x <= `PLAY_X0;
			end else if (btn_right && !btn_left) begin
				if (player_x + PLAYER_SPEED <= PLAYER_MAX_X)
					player_x <= player_x + PLAYER_SPEED;
				else
					player_x <= PLAYER_MAX_X;
			end

			if (btn_up && !btn_down) begin
				if (player_y >= `PLAY_Y0 + PLAYER_SPEED)
					player_y <= player_y - PLAYER_SPEED;
				else
					player_y <= `PLAY_Y0;
			end else if (btn_down && !btn_up) begin
				if (player_y + PLAYER_SPEED <= PLAYER_MAX_Y)
					player_y <= player_y + PLAYER_SPEED;
				else
					player_y <= PLAYER_MAX_Y;
			end

			if (take_damage) begin
				damage_timer <= DAMAGE_IFRAMES;
				if (player_hp > 1) begin
					player_hp <= player_hp - 1'b1;
				end else begin
					player_hp <= 0;
					state <= S_OVER;
					if (score_bcd > high_score_bcd)
						high_score_bcd <= score_bcd;
				end
			end else if (damage_timer != 0) begin
				damage_timer <= damage_timer - 1'b1;
			end

			if (take_pickup) begin
				shoot_unlocked <= 1;
				pickup_valid <= 0;
			end else if (!shoot_unlocked) begin
				if (pickup_valid) begin
					if (pickup_y + ENEMY_SPEED >= `PLAY_Y1) begin
						pickup_valid <= 0;
						unlock_wait <= UNLOCK_RETRY;
					end else begin
						pickup_y <= pickup_y + ENEMY_SPEED;
					end
				end else if (unlock_wait != 0) begin
					unlock_wait <= unlock_wait - 1'b1;
				end else begin
					pickup_valid <= 1;
					pickup_x <= pickup_x_candidate;
					pickup_y <= `PLAY_Y0;
				end
			end

			if (take_kill) begin
				if (score >= 989) begin
					score <= 999;
					score_bcd <= 12'h999;
				end else begin
					score <= score + 10;
					score_bcd <= bcd_add_ten(score_bcd);
				end
			end

			for (i = 0; i < MAX_ENEMY; i = i + 1) begin
				if (enemy_valid[i]) begin
					if (take_enemy_collision && i == player_enemy_idx) begin
						enemy_valid[i] <= 0;
					end else if (take_kill && i == hit_enemy_idx) begin
						enemy_valid[i] <= 0;
					end else if (enemy_y[i] + ENEMY_SPEED >= `PLAY_Y1) begin
						enemy_valid[i] <= 0;
					end else begin
						enemy_y[i] <= enemy_y[i] + ENEMY_SPEED;
					end
				end
			end

			if (enemy_spawn_cnt != 0) begin
				enemy_spawn_cnt <= enemy_spawn_cnt - 1'b1;
			end else if (free_enemy_valid && spawn_candidate_valid) begin
				enemy_valid[free_enemy_idx] <= 1;
				enemy_x[free_enemy_idx] <= spawn_x_candidate;
				enemy_y[free_enemy_idx] <= `PLAY_Y0;
				enemy_spawn_cnt <= ENEMY_SPAWN_PERIOD - 1;
			end

			for (i = 0; i < MAX_PSHOT; i = i + 1) begin
				if (pshot_valid[i]) begin
					if (take_kill && i == hit_pshot_idx) begin
						pshot_valid[i] <= 0;
					end else if (pshot_y[i] <= `PLAY_Y0 + PSHOT_SPEED) begin
						pshot_valid[i] <= 0;
					end else begin
						pshot_y[i] <= pshot_y[i] - PSHOT_SPEED;
					end
				end
			end

			if (launch_pshot) begin
				pshot_valid[free_pshot_idx] <= 1;
				pshot_x[free_pshot_idx] <=
					player_x + (`PLAYER_W >> 1) - (`PLAYER_SHOT_W >> 1);
				pshot_y[free_pshot_idx] <=
					player_y > `PLAYER_SHOT_H ?
					player_y - `PLAYER_SHOT_H : `PLAY_Y0;
				fire_cooldown <= FIRE_PERIOD - 1;
			end else if (fire_cooldown != 0) begin
				fire_cooldown <= fire_cooldown - 1'b1;
			end

			for (i = 0; i < MAX_ESHOT; i = i + 1) begin
				if (eshot_valid[i]) begin
					if (player_eshot_event && i == player_eshot_idx) begin
						eshot_valid[i] <= 0;
					end else if (eshot_y[i] + ESHOT_SPEED >= `PLAY_Y1) begin
						eshot_valid[i] <= 0;
					end else begin
						eshot_y[i] <= eshot_y[i] + ESHOT_SPEED;
					end
				end
			end

			if (enemy_fire_cnt != 0) begin
				enemy_fire_cnt <= enemy_fire_cnt - 1'b1;
			end else begin
				if (launch_eshot) begin
					eshot_valid[free_eshot_idx] <= 1;
					eshot_x[free_eshot_idx] <=
						enemy_x[enemy_fire_cursor] +
						(`ENEMY_W >> 1) - (`ENEMY_SHOT_W >> 1);
					eshot_y[free_eshot_idx] <=
						enemy_y[enemy_fire_cursor] + `ENEMY_H;
					enemy_fire_cnt <= ENEMY_FIRE_PERIOD - 1;
				end

				if (enemy_fire_cursor == MAX_ENEMY - 1)
					enemy_fire_cursor <= 0;
				else
					enemy_fire_cursor <= enemy_fire_cursor + 1'b1;
			end
		end
	end
end

endmodule
