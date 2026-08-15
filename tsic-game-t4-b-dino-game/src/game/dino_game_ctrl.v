`timescale 1ns / 1ps
`include "game/dino_defs.vh"

module dino_game_ctrl #(
	parameter MAX_OBJ = 8,
	parameter LANE_BITS = 3,
	parameter OBJ_Y_BITS = 10,
	parameter TIMER_START = 60,
	parameter FPS = 60,
	parameter PLAYER_START_X = 288,
	parameter PLAYER_SPEED = 6,
	parameter TRANSITION_FRAMES = 16,
	parameter FEEDBACK_FRAMES = 30
) (
	input clk,
	input resetn,
	input frame_tick,

	input btn_left,
	input btn_right,
	input btn_start,
	input btn_skill,
	input play_request,
	input skin_request,
	input skin_done,
	input skin_cancel,

	output reg [2:0] game_state,
	output reg [4:0] transition_timer,
	output reg [9:0] player_x,
	output reg player_dir,

	output reg [MAX_OBJ-1:0] obj_valid_bus,
	output reg [MAX_OBJ*LANE_BITS-1:0] obj_lane_bus,
	output reg [MAX_OBJ*OBJ_Y_BITS-1:0] obj_ypos_bus,
	output reg [MAX_OBJ*3-1:0] obj_type_bus,

	output reg [7:0] timer,
	output reg [9:0] score,
	output [11:0] timer_bcd,
	output [11:0] score_bcd,
	output [11:0] high_score_bcd,
	output reg [3:0] shield_seconds,
	output reg [5:0] feedback_timer,
	output reg [2:0] feedback_kind,
	output reg feedback_negative,
	output reg [3:0] feedback_value,
	output reg [7:0] animation_phase
);

localparam [9:0] PLAYER_MAX_X = 10'd640 - `DINO_PLAYER_W;
localparam [9:0] OBJECT_GROUND_Y = `DINO_PLAYFIELD_BOTTOM - `DINO_OBJECT_H;

reg [LANE_BITS-1:0] obj_lane [0:MAX_OBJ-1];
reg [OBJ_Y_BITS-1:0] obj_ypos [0:MAX_OBJ-1];
reg [2:0] obj_type [0:MAX_OBJ-1];
reg [9:0] high_score;
reg [5:0] second_frame_count;
reg [5:0] spawn_count;
reg btn_start_q;
reg btn_skill_q;
reg hit_valid_q;
reg [3:0] hit_index_q;
reg [2:0] hit_type_q;

wire start_rise = btn_start && !btn_start_q;
wire skill_rise = btn_skill && !btn_skill_q;
wire [2:0] fall_speed = timer > 8'd40 ? 3'd3 :
						 timer > 8'd20 ? 3'd4 : 3'd5;
wire [5:0] spawn_reload = timer > 8'd40 ? 6'd35 :
						  timer > 8'd20 ? 6'd29 : 6'd23;

wire [10:0] spawn_data;
wire spawn_empty;
wire spawn_full_unused;
wire [2:0] spawn_level_unused;
wire spawn_pop;
wire spawn_resetn = resetn && game_state != `DINO_STATE_TITLE &&
	game_state != `DINO_STATE_SKIN && game_state != `DINO_STATE_OVER;

spawn_queue #(
	.FIFO_DEPTH(4),
	.FIFO_ADDR_W(2),
	.POS_SEED(32'hD10D_2026),
	.TYPE_SEED(32'h4B00_CAFE)
) u_spawn_queue (
	.clk(clk),
	.resetn(spawn_resetn),
	.enable(game_state == `DINO_STATE_PLAY),
	.pop(spawn_pop),
	.spawn_data(spawn_data),
	.empty(spawn_empty),
	.full(spawn_full_unused),
	.level(spawn_level_unused)
);

integer free_i;
reg free_valid;
reg [3:0] free_index;
always @(*) begin
	free_valid = 1'b0;
	free_index = 4'd0;
	for (free_i = 0; free_i < MAX_OBJ; free_i = free_i + 1) begin
		if (!free_valid && !obj_valid_bus[free_i]) begin
			free_valid = 1'b1;
			free_index = free_i[3:0];
		end
	end
end

assign spawn_pop = frame_tick && game_state == `DINO_STATE_PLAY &&
	spawn_count == 0 && !spawn_empty && free_valid;
wire [2:0] spawn_lane = spawn_data[9:7];
wire [2:0] spawn_type = spawn_data[2:0];

function [9:0] lane_x;
	input [LANE_BITS-1:0] lane;
	begin
		lane_x = 10'd24 + lane * 10'd88;
	end
endfunction

integer hit_i;
reg hit_valid;
reg [3:0] hit_index;
reg [9:0] hit_x;
always @(*) begin
	hit_valid = 1'b0;
	hit_index = 4'd0;
	hit_x = 10'd0;
	for (hit_i = 0; hit_i < MAX_OBJ; hit_i = hit_i + 1) begin
		hit_x = lane_x(obj_lane[hit_i]);
		if (!hit_valid && obj_valid_bus[hit_i] &&
			player_x < hit_x + `DINO_OBJECT_W &&
			player_x + `DINO_PLAYER_W > hit_x &&
			`DINO_PLAYER_Y + 10'd10 < obj_ypos[hit_i] + `DINO_OBJECT_H &&
			`DINO_PLAYER_Y + `DINO_PLAYER_H > obj_ypos[hit_i]) begin
			hit_valid = 1'b1;
			hit_index = hit_i[3:0];
		end
	end
end

// Collision geometry is stable for the entire frame.  Capture the selected
// slot/type on the pixel clock so the frame-tick score path starts at these
// registers instead of traversing all AABB checks, the priority encoder,
// the type mux and the score/high-score logic in one cycle.
always @(posedge clk) begin
	if (!resetn) begin
		hit_valid_q <= 1'b0;
		hit_index_q <= 4'd0;
		hit_type_q <= 3'd0;
	end else begin
		hit_valid_q <= hit_valid;
		hit_index_q <= hit_index;
		if (hit_valid)
			hit_type_q <= obj_type[hit_index];
		else
			hit_type_q <= 3'd0;
	end
end

reg [9:0] score_after_hit;
reg [7:0] timer_after_hit;
reg [3:0] shield_after_hit;
reg [2:0] feedback_kind_next;
reg feedback_negative_next;
reg [3:0] feedback_value_next;
reg signed [10:0] score_sum;

always @(*) begin
	score_after_hit = score;
	timer_after_hit = timer;
	shield_after_hit = shield_seconds;
	feedback_kind_next = hit_valid_q ? hit_type_q : 3'd0;
	feedback_negative_next = 1'b0;
	feedback_value_next = 4'd0;
	score_sum = $signed({1'b0, score});

	if (hit_valid_q) begin
		case (hit_type_q)
			`DINO_TYPE_BERRY: begin
				score_sum = $signed({1'b0, score}) + 11'sd1;
				feedback_value_next = 4'd1;
			end
			`DINO_TYPE_EGG: begin
				score_sum = $signed({1'b0, score}) + 11'sd3;
				feedback_value_next = 4'd3;
			end
			`DINO_TYPE_FOSSIL: begin
				score_sum = $signed({1'b0, score}) + 11'sd5;
				feedback_value_next = 4'd5;
			end
			`DINO_TYPE_ROCK: begin
				if (shield_seconds != 0) begin
					shield_after_hit = 4'd0;
					feedback_kind_next = `DINO_TYPE_SHIELD;
				end else begin
					score_sum = $signed({1'b0, score}) - 11'sd3;
					feedback_negative_next = 1'b1;
					feedback_value_next = 4'd3;
				end
			end
			`DINO_TYPE_METEOR: begin
				if (shield_seconds != 0) begin
					shield_after_hit = 4'd0;
					feedback_kind_next = `DINO_TYPE_SHIELD;
				end else begin
					score_sum = $signed({1'b0, score}) - 11'sd5;
					feedback_negative_next = 1'b1;
					feedback_value_next = 4'd5;
				end
			end
			`DINO_TYPE_TIME: begin
				timer_after_hit = timer > 8'd94 ? 8'd99 : timer + 8'd5;
				feedback_value_next = 4'd5;
			end
			`DINO_TYPE_SHIELD: begin
				shield_after_hit = 4'd5;
				feedback_value_next = 4'd5;
			end
			default: begin end
		endcase

		if (score_sum < 0)
			score_after_hit = 10'd0;
		else if (score_sum > 999)
			score_after_hit = 10'd999;
		else
			score_after_hit = score_sum[9:0];
	end
end

bin2bcd #(.BIN_BITS(8)) u_timer_bcd (
	.bin(timer),
	.bcd(timer_bcd)
);

bin2bcd #(.BIN_BITS(10)) u_score_bcd (
	.bin(score),
	.bcd(score_bcd)
);

bin2bcd #(.BIN_BITS(10)) u_high_bcd (
	.bin(high_score),
	.bcd(high_score_bcd)
);

integer pack_i;
always @(*) begin
	obj_lane_bus = 0;
	obj_ypos_bus = 0;
	obj_type_bus = 0;
	for (pack_i = 0; pack_i < MAX_OBJ; pack_i = pack_i + 1) begin
		obj_lane_bus[pack_i*LANE_BITS +: LANE_BITS] = obj_lane[pack_i];
		obj_ypos_bus[pack_i*OBJ_Y_BITS +: OBJ_Y_BITS] = obj_ypos[pack_i];
		obj_type_bus[pack_i*3 +: 3] = obj_type[pack_i];
	end
end

integer i;
always @(posedge clk) begin
	if (!resetn) begin
		game_state <= `DINO_STATE_TITLE;
		transition_timer <= 5'd0;
		player_x <= PLAYER_START_X;
		player_dir <= 1'b1;
		obj_valid_bus <= 0;
		timer <= TIMER_START;
		score <= 10'd0;
		high_score <= 10'd0;
		shield_seconds <= 4'd0;
		feedback_timer <= 6'd0;
		feedback_kind <= 3'd0;
		feedback_negative <= 1'b0;
		feedback_value <= 4'd0;
		second_frame_count <= 6'd0;
		spawn_count <= 6'd15;
		btn_start_q <= 1'b0;
		btn_skill_q <= 1'b0;
		animation_phase <= 8'd0;
		for (i = 0; i < MAX_OBJ; i = i + 1) begin
			obj_lane[i] <= 0;
			obj_ypos[i] <= 0;
			obj_type[i] <= 0;
		end
	end else begin
		btn_start_q <= btn_start;
		btn_skill_q <= btn_skill;

		if (frame_tick)
			animation_phase <= animation_phase + 8'd1;

		case (game_state)
			`DINO_STATE_TITLE: begin
				transition_timer <= 5'd0;
				if (play_request) begin
					game_state <= `DINO_STATE_START;
					transition_timer <= 5'd0;
					player_x <= PLAYER_START_X;
					player_dir <= 1'b1;
					obj_valid_bus <= 0;
					timer <= TIMER_START;
					score <= 10'd0;
					shield_seconds <= 4'd0;
					feedback_timer <= 6'd0;
					second_frame_count <= 6'd0;
					spawn_count <= 6'd15;
				end else if (skin_request) begin
					game_state <= `DINO_STATE_SKIN;
				end
			end

			`DINO_STATE_SKIN: begin
				if (skin_done || skin_cancel)
					game_state <= `DINO_STATE_TITLE;
			end

			`DINO_STATE_START: begin
				if (frame_tick) begin
					if (transition_timer == TRANSITION_FRAMES - 1) begin
						transition_timer <= 5'd0;
						game_state <= `DINO_STATE_PLAY;
					end else begin
						transition_timer <= transition_timer + 5'd1;
					end
				end
			end

			`DINO_STATE_PLAY: begin
				if (skill_rise) begin
					game_state <= `DINO_STATE_PAUSE;
				end else if (frame_tick) begin
					if (btn_left && !btn_right) begin
						player_x <= player_x > PLAYER_SPEED ?
							player_x - PLAYER_SPEED : 10'd0;
						player_dir <= 1'b0;
					end else if (btn_right && !btn_left) begin
						player_x <= player_x + PLAYER_SPEED < PLAYER_MAX_X ?
							player_x + PLAYER_SPEED : PLAYER_MAX_X;
						player_dir <= 1'b1;
					end

					if (feedback_timer != 0)
						feedback_timer <= feedback_timer - 6'd1;

					for (i = 0; i < MAX_OBJ; i = i + 1) begin
						if (obj_valid_bus[i]) begin
							if ((hit_valid_q && hit_index_q == i) ||
								obj_ypos[i] >= OBJECT_GROUND_Y) begin
								obj_valid_bus[i] <= 1'b0;
							end else begin
								obj_ypos[i] <= obj_ypos[i] + fall_speed;
							end
						end
					end

					if (spawn_pop) begin
						obj_valid_bus[free_index] <= 1'b1;
						obj_lane[free_index] <= spawn_lane;
						obj_ypos[free_index] <= 0;
						obj_type[free_index] <= spawn_type;
						spawn_count <= spawn_reload;
					end else if (spawn_count != 0) begin
						spawn_count <= spawn_count - 6'd1;
					end

					if (hit_valid_q) begin
						score <= score_after_hit;
						shield_seconds <= shield_after_hit;
						feedback_timer <= FEEDBACK_FRAMES;
						feedback_kind <= feedback_kind_next;
						feedback_negative <= feedback_negative_next;
						feedback_value <= feedback_value_next;
					end

					if (second_frame_count == FPS - 1) begin
						second_frame_count <= 6'd0;
						if (!hit_valid_q || feedback_kind_next != `DINO_TYPE_SHIELD) begin
							if (shield_after_hit != 0)
								shield_seconds <= shield_after_hit - 4'd1;
						end

						if (timer_after_hit <= 1) begin
							timer <= 8'd0;
							game_state <= `DINO_STATE_OVER_WIPE;
							transition_timer <= 5'd0;
							if (score_after_hit > high_score)
								high_score <= score_after_hit;
						end else begin
							timer <= timer_after_hit - 8'd1;
						end
					end else begin
						second_frame_count <= second_frame_count + 6'd1;
						if (hit_valid_q)
							timer <= timer_after_hit;
					end
				end
			end

			`DINO_STATE_PAUSE: begin
				if (skill_rise || start_rise)
					game_state <= `DINO_STATE_PLAY;
			end

			`DINO_STATE_OVER_WIPE: begin
				if (frame_tick) begin
					if (transition_timer == TRANSITION_FRAMES - 1) begin
						transition_timer <= 5'd0;
						game_state <= `DINO_STATE_OVER;
					end else begin
						transition_timer <= transition_timer + 5'd1;
					end
				end
			end

			`DINO_STATE_OVER: begin
				if (start_rise) begin
					game_state <= `DINO_STATE_START;
					transition_timer <= 5'd0;
					player_x <= PLAYER_START_X;
					player_dir <= 1'b1;
					obj_valid_bus <= 0;
					timer <= TIMER_START;
					score <= 10'd0;
					shield_seconds <= 4'd0;
					feedback_timer <= 6'd0;
					second_frame_count <= 6'd0;
					spawn_count <= 6'd15;
				end else if (skill_rise) begin
					game_state <= `DINO_STATE_TITLE;
				end
			end

			default: game_state <= `DINO_STATE_TITLE;
		endcase
	end
end
endmodule
