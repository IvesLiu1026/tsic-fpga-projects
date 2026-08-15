`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

// Simulation-only top for interactive World IC Cup play.  It visits one
// representative physical pixel for each 2x2 logical block, but preserves the
// renderer's horizontal-blank drop scan and three-stage latency exactly.
module coinfall_fast_sim_top (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        btn_action,
    input  wire        btn_kick,
    input  wire        btn_menu,
    output wire [23:0] rgb,
    output reg         pixel_valid
);
    localparam [1:0] PH_FRAME     = 2'd0;
    localparam [1:0] PH_SCAN_INIT = 2'd1;
    localparam [1:0] PH_SCAN_SLOT = 2'd2;
    localparam [1:0] PH_ACTIVE    = 2'd3;

    reg [1:0] phase;
    reg [7:0] logical_y;
    reg [8:0] logical_x;
    reg [2:0] scan_slot;

    wire frame_tick = phase == PH_FRAME;
    wire source_valid = phase == PH_ACTIVE;
    wire [9:0] scan_y = logical_y == 0
        ? 10'd524 : {1'b0, logical_y, 1'b0}-10'd1;
    wire [9:0] pixel_x =
        phase == PH_SCAN_INIT ? 10'd640 :
        phase == PH_SCAN_SLOT ? 10'd641+{7'd0,scan_slot} :
        phase == PH_ACTIVE ? {logical_x,1'b0} : 10'd0;
    wire [9:0] pixel_y =
        phase == PH_ACTIVE ? {1'b0,logical_y,1'b0} :
        phase == PH_FRAME ? 10'd0 : scan_y;

    always @(posedge clk) begin
        if (!resetn) begin
            phase <= PH_FRAME;
            logical_y <= 0;
            logical_x <= 0;
            scan_slot <= 0;
        end else begin
            case (phase)
                PH_FRAME: begin
                    logical_y <= 0;
                    logical_x <= 0;
                    scan_slot <= 0;
                    phase <= PH_SCAN_INIT;
                end
                PH_SCAN_INIT: begin
                    scan_slot <= 0;
                    phase <= PH_SCAN_SLOT;
                end
                PH_SCAN_SLOT: begin
                    if (scan_slot == 3'd7) begin
                        logical_x <= 0;
                        phase <= PH_ACTIVE;
                    end else begin
                        scan_slot <= scan_slot + 1'b1;
                    end
                end
                default: begin
                    if (logical_x == 9'd319) begin
                        logical_x <= 0;
                        if (logical_y == 8'd239) begin
                            logical_y <= 0;
                            phase <= PH_FRAME;
                        end else begin
                            logical_y <= logical_y + 1'b1;
                            phase <= PH_SCAN_INIT;
                        end
                    end else begin
                        logical_x <= logical_x + 1'b1;
                    end
                end
            endcase
        end
    end

    wire [2:0] state;
    wire [15:0] frame_id;
    wire [8:0] player_x;
    wire [2:0] selected_player;
    wire [6:0] time_left;
    wire [19:0] score;
    wire [19:0] high_score;
    wire [19:0] rank2_score;
    wire [19:0] rank3_score;
    wire [2:0] quiz_index;
    wire quiz_choice;
    wire quiz_correct_side;
    wire last_answer_correct;
    wire [5:0] kick_timer;
    wire [2:0] effect_kind;
    wire [9:0] effect_timer;
    wire [6:0] water_level;
    wire flood_active;
    wire [5:0] letter_mask;
    wire easter_complete;
    wire [9:0] skill_cooldown;
    wire [9:0] skill_timer;
    wire [5:0] skill_flash;
    wire [2:0] skill_charge;
    wire roulette_on;
    wire [3:0] roulette_candidate;
    wire [3:0] active_skill;
    wire [7:0] roulette_timer;
    wire roulette_skill_on;
    wire [5:0] roulette_flash;
    wire [7:0] combo_count;
    wire [1:0] combo_bonus;
    wire [3:0] combo_progress;
    wire [5:0] combo_flash;
    wire [`CF_DROP_SLOTS-1:0] drop_valid;
    wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus;
    wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus;
    wire [`CF_DROP_SLOTS*4-1:0] drop_type_bus;
    wire [`CF_DROP_SLOTS*3-1:0] drop_letter_bus;
    wire [4:0] collect_flash;
    wire [4:0] hit_flash;

    coinfall_state u_state (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .btn_left(btn_left), .btn_right(btn_right),
        .btn_action(btn_action), .btn_kick(btn_kick), .btn_menu(btn_menu),
        .state(state), .frame_id(frame_id), .player_x(player_x),
        .selected_player(selected_player), .time_left(time_left),
        .score(score), .high_score(high_score),
        .rank2_score(rank2_score), .rank3_score(rank3_score),
        .quiz_index(quiz_index), .quiz_choice(quiz_choice),
        .quiz_correct_side(quiz_correct_side),
        .last_answer_correct(last_answer_correct), .kick_timer(kick_timer),
        .effect_kind(effect_kind), .effect_timer(effect_timer),
        .water_level(water_level), .flood_active(flood_active),
        .letter_mask(letter_mask), .easter_complete(easter_complete),
        .skill_cooldown(skill_cooldown), .skill_timer(skill_timer),
        .skill_flash(skill_flash),
        .skill_charge(skill_charge), .roulette_on(roulette_on),
        .roulette_candidate(roulette_candidate),
        .active_skill(active_skill), .roulette_timer(roulette_timer),
        .roulette_skill_on(roulette_skill_on),
        .roulette_flash(roulette_flash), .combo_count(combo_count),
        .combo_bonus(combo_bonus), .combo_progress(combo_progress),
        .combo_flash(combo_flash),
        .drop_valid(drop_valid), .drop_x_bus(drop_x_bus),
        .drop_y_bus(drop_y_bus), .drop_type_bus(drop_type_bus),
        .drop_letter_bus(drop_letter_bus),
        .collect_flash(collect_flash), .hit_flash(hit_flash)
    );

    wire [23:0] score_bcd;
    wire [23:0] high_score_bcd;
    wire [23:0] rank2_score_bcd;
    wire [23:0] rank3_score_bcd;
    wire [11:0] time_bcd;
    wire [11:0] combo_bcd;
    wire [11:0] roulette_bcd;
    coinfall_bcd_display u_bcd (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .score(score), .high_score(high_score),
        .rank2_score(rank2_score), .rank3_score(rank3_score),
        .coins({5'd0,time_left}), .combo_count(combo_count),
        .roulette_timer(roulette_timer), .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd), .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd), .coin_bcd(time_bcd),
        .combo_bcd(combo_bcd), .roulette_bcd(roulette_bcd)
    );

    coinfall_renderer u_renderer (
        .clk(clk), .resetn(resetn), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .state(state), .frame_id(frame_id), .player_x(player_x),
        .selected_player(selected_player), .time_left(time_left),
        .time_bcd(time_bcd), .score_bcd(score_bcd),
        .high_score_bcd(high_score_bcd), .rank2_score_bcd(rank2_score_bcd),
        .rank3_score_bcd(rank3_score_bcd), .quiz_index(quiz_index),
        .quiz_choice(quiz_choice), .quiz_correct_side(quiz_correct_side),
        .last_answer_correct(last_answer_correct), .kick_timer(kick_timer),
        .effect_kind(effect_kind), .effect_timer(effect_timer),
        .water_level(water_level), .flood_active(flood_active),
        .letter_mask(letter_mask), .easter_complete(easter_complete),
        .skill_cooldown(skill_cooldown), .skill_timer(skill_timer),
        .skill_flash(skill_flash),
        .skill_charge(skill_charge), .roulette_on(roulette_on),
        .roulette_candidate(roulette_candidate),
        .active_skill(active_skill), .roulette_timer(roulette_timer),
        .roulette_skill_on(roulette_skill_on),
        .roulette_flash(roulette_flash), .roulette_bcd(roulette_bcd),
        .combo_count(combo_count), .combo_bcd(combo_bcd),
        .combo_bonus(combo_bonus), .combo_progress(combo_progress),
        .combo_flash(combo_flash),
        .drop_valid(drop_valid), .drop_x_bus(drop_x_bus),
        .drop_y_bus(drop_y_bus), .drop_type_bus(drop_type_bus),
        .drop_letter_bus(drop_letter_bus),
        .collect_flash(collect_flash), .hit_flash(hit_flash), .rgb(rgb)
    );

    reg valid_d1;
    reg valid_d2;
    always @(posedge clk) begin
        if (!resetn) begin
            valid_d1 <= 0;
            valid_d2 <= 0;
            pixel_valid <= 0;
        end else begin
            valid_d1 <= source_valid;
            valid_d2 <= valid_d1;
            pixel_valid <= valid_d2;
        end
    end
endmodule
