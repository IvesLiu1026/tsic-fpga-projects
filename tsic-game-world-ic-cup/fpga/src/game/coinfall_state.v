`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module coinfall_state (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        btn_action,
    input  wire        btn_kick,
    input  wire        btn_menu,

    output reg  [2:0]  state,
    output reg  [15:0] frame_id,
    output reg  [8:0]  player_x,
    output reg  [2:0]  selected_player,
    output reg  [6:0]  time_left,
    output reg  [19:0] score,
    output reg  [19:0] high_score,
    output reg  [19:0] rank2_score,
    output reg  [19:0] rank3_score,
    output reg  [2:0]  quiz_index,
    output reg         quiz_choice,
    output reg         quiz_correct_side,
    output reg         last_answer_correct,
    output reg  [5:0]  kick_timer,
    output reg  [2:0]  effect_kind,
    output reg  [9:0]  effect_timer,
    output reg  [6:0]  water_level,
    output reg         flood_active,
    output reg  [5:0]  letter_mask,
    output reg         easter_complete,

    // Selected-player ACTION skill.  This remains independent from the
    // automatic charge roulette below.
    output reg  [9:0]  skill_cooldown,
    output reg  [9:0]  skill_timer,
    output reg  [5:0]  skill_flash,

    output reg  [2:0]  skill_charge,
    output wire        roulette_on,
    output wire [3:0]  roulette_candidate,
    output wire [3:0]  active_skill,
    output wire [7:0]  roulette_timer,
    output wire        roulette_skill_on,
    output reg  [5:0]  roulette_flash,
    output reg  [7:0]  combo_count,
    output reg  [1:0]  combo_bonus,
    output reg  [3:0]  combo_progress,
    output reg  [5:0]  combo_flash,

    output reg  [`CF_DROP_SLOTS-1:0] drop_valid,
    output wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus,
    output wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus,
    output wire [`CF_DROP_SLOTS*4-1:0] drop_type_bus,
    output wire [`CF_DROP_SLOTS*3-1:0] drop_letter_bus,
    output reg  [4:0]  collect_flash,
    output reg  [4:0]  hit_flash
);
    localparam [9:0] EFFECT_EIGHT_SECONDS = 10'd480;
    localparam [9:0] EFFECT_SIX_SECONDS   = 10'd360;
    localparam [6:0] EFFECT_PROMPT_FRAMES = 7'd60;
    localparam [9:0] SKILL_COOLDOWN_FRAMES = 10'd900;
    localparam [9:0] SKILL_GUARD_FRAMES    = 10'd480;
    localparam [9:0] SKILL_BOOST_FRAMES    = 10'd360;
    localparam [5:0] SKILL_FLASH_FRAMES    = 6'd60;

    // Arrays remain named and visible to simulation so a testbench can place
    // a precise pickup without depending on the random rain scheduler.
    reg [8:0] drop_x [0:`CF_DROP_SLOTS-1];
    reg [7:0] drop_y [0:`CF_DROP_SLOTS-1];
    reg [3:0] drop_type [0:`CF_DROP_SLOTS-1];
    reg [2:0] drop_letter [0:`CF_DROP_SLOTS-1];
    reg [`CF_DROP_SLOTS-1:0] drop_bounced;
    reg [`CF_DROP_SLOTS-1:0] drop_rising;

    genvar bus_slot;
    generate
        for (bus_slot = 0; bus_slot < `CF_DROP_SLOTS;
             bus_slot = bus_slot + 1) begin : g_drop_bus
            assign drop_x_bus[bus_slot*9 +: 9] = drop_x[bus_slot];
            assign drop_y_bus[bus_slot*8 +: 8] = drop_y[bus_slot];
            assign drop_type_bus[bus_slot*4 +: 4] =
                drop_type[bus_slot];
            assign drop_letter_bus[bus_slot*3 +: 3] =
                drop_letter[bus_slot];
        end
    endgenerate

    reg prev_left;
    reg prev_right;
    reg prev_action;
    reg prev_kick;
    reg prev_menu;
    reg left_pending;
    reg right_pending;
    reg action_pending;
    reg kick_pending;
    reg menu_pending;
    reg quiz_ready;

    wire left_rise = btn_left & ~prev_left;
    wire right_rise = btn_right & ~prev_right;
    wire action_rise = btn_action & ~prev_action;
    wire kick_rise = btn_kick & ~prev_kick;
    wire menu_rise = btn_menu & ~prev_menu;
    wire left_event = left_pending | left_rise;
    wire right_event = right_pending | right_rise;
    wire action_event = action_pending | action_rise;
    wire kick_event = kick_pending | kick_rise;
    wire menu_event = menu_pending | menu_rise;

    reg [15:0] lfsr;
    reg [5:0] second_counter;
    reg [5:0] spawn_counter;
    reg [19:0] next_pk_score;
    reg [6:0] effect_prompt_timer;
    reg [1:0] good_effect_cursor;
    reg       bad_effect_toggle;
    reg       resume_timed_effect;
    reg [2:0] saved_effect_kind;
    reg [9:0] saved_effect_timer;
    reg [1:0] flood_spawn_phase;
    reg [2:0] next_letter;
    // Up to fifteen correct-PK rewards can wait behind an active skill.  A
    // 15-second skill cannot reach that many fresh PKs with the eight-slot
    // field/quiz clear cycle, so no earned spin is lost in one busy window.
    reg [3:0] reward_spin_count;
    reg reward_spin_inflight;
    reg lightning_quiz_pending;
    reg lightning_finalize;

    // One drop is updated per pixel clock after every frame tick.
    reg       scan_active;
    reg [2:0] scan_index;
    reg       scan_spawn_pending;
    reg       scan_spawn_done;
    reg       scan_effect_active;
    reg [2:0] scan_effect_kind;

    // VAR reversal, red-card remapping, and Lightning each sweep one slot per
    // pixel clock.  This avoids an eight-object combinational critical path.
    // 0=idle, 1=clear bad objects, 2=turn all objects into red cards,
    // 3=Lightning-collect every positive object.
    reg [1:0] effect_sweep_mode;
    reg [2:0] effect_sweep_index;

    reg [9:0] slot_x_work;
    reg [8:0] slot_y_work;
    reg [3:0] slot_kind_work;
    reg [19:0] score_work;
    reg answer_correct_work;
    reg [2:0] chosen_effect_work;
    reg       score_op_pending;
    reg       score_op_add;
    reg [5:0] score_op_amount;
    reg       score_op_quiz_eligible;
    reg       score_op_lightning;

    wire skill_force_start = state == `CF_STATE_PLAY &&
                             reward_spin_count != 0 &&
                             !roulette_on && !roulette_skill_on;
    wire skill_start;
    wire skill_magnet_on = roulette_skill_on &&
                           active_skill == `CF_SKILL_MAGNET;
    wire skill_double_on = roulette_skill_on &&
                           active_skill == `CF_SKILL_DOUBLE_SCORE;
    wire skill_speed_on = roulette_skill_on &&
                          active_skill == `CF_SKILL_SPEED_BOOST;
    wire skill_guard_on = roulette_skill_on &&
                          active_skill == `CF_SKILL_GUARD;
    wire skill_shield_on = roulette_skill_on &&
                           active_skill == `CF_SKILL_SHIELD;
    wire skill_star_on = roulette_skill_on &&
                         active_skill == `CF_SKILL_STAR_RAIN;
    wire skill_gambler_on = roulette_skill_on &&
                            active_skill == `CF_SKILL_GAMBLER;
    wire skill_portal_on = roulette_skill_on &&
                           active_skill == `CF_SKILL_PORTAL;
    wire skill_slow_on = roulette_skill_on &&
                         active_skill == `CF_SKILL_SLOW_FALL;
    wire skill_trampoline_on = roulette_skill_on &&
                               active_skill == `CF_SKILL_TRAMPOLINE;
    wire lightning_start = skill_start &&
                           active_skill == `CF_SKILL_LIGHTNING;
    wire [3:0] player_step = skill_speed_on ? 4'd6 : 4'd4;

    coinfall_skill_roulette u_skill_roulette (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick && state == `CF_STATE_PLAY),
        .restart(state == `CF_STATE_SELECT || state == `CF_STATE_OVER),
        .force_start(skill_force_start),
        .skill_charge(skill_charge),
        .roulette_on(roulette_on),
        .roulette_candidate(roulette_candidate),
        .active_skill(active_skill),
        .skill_timer(roulette_timer),
        .skill_on(roulette_skill_on),
        .skill_start(skill_start)
    );

    function is_bad_drop;
        input [3:0] kind;
        begin
            is_bad_drop = kind == `CF_DROP_MINUS3 ||
                          kind == `CF_DROP_MINUS5 ||
                          kind == `CF_DROP_RED_CARD;
        end
    endfunction

    function is_positive_drop;
        input [3:0] kind;
        begin
            is_positive_drop = kind == `CF_DROP_PLUS1 ||
                               kind == `CF_DROP_PLUS3 ||
                               kind == `CF_DROP_PLUS5;
        end
    endfunction

    function [4:0] base_points;
        input [3:0] kind;
        begin
            case (kind)
                `CF_DROP_PLUS1: base_points = 5'd1;
                `CF_DROP_PLUS3,
                `CF_DROP_MINUS3: base_points = 5'd3;
                `CF_DROP_PLUS5,
                `CF_DROP_MINUS5: base_points = 5'd5;
                `CF_DROP_RED_CARD: base_points = 5'd10;
                default: base_points = 5'd0;
            endcase
        end
    endfunction

    // Score percentages are deliberately table/shift based.  The largest
    // base award is ten, so this is smaller and faster than synthesizing a
    // divider while retaining the source game's round-up behavior.
    function [5:0] with_combo_bonus;
        input [4:0] points;
        input [1:0] bonus;
        reg [4:0] extra;
        begin
            extra = 5'd0;
            if (points != 0) begin
                case (bonus)
                    `CF_BONUS_10:
                        extra = points > 5'd10 ? 5'd2 : 5'd1;
                    `CF_BONUS_20: begin
                        if (points > 5'd15)
                            extra = 5'd4;
                        else if (points > 5'd10)
                            extra = 5'd3;
                        else if (points > 5'd5)
                            extra = 5'd2;
                        else
                            extra = 5'd1;
                    end
                    `CF_BONUS_50:
                        extra = (points + 1'b1) >> 1;
                    default: extra = 5'd0;
                endcase
            end
            with_combo_bonus = {1'b0,points} + {1'b0,extra};
        end
    endfunction

    function [5:0] positive_award;
        input [3:0] kind;
        input       role_double;
        input       roulette_double;
        input [1:0] bonus;
        reg [4:0] points;
        begin
            points = base_points(kind);
            // Character INNOVATION and roulette DOUBLE SCORE stack to x4;
            // the combo percentage is applied only after both multipliers.
            if (role_double)
                points = points << 1;
            if (roulette_double)
                points = points << 1;
            positive_award = with_combo_bonus(points, bonus);
        end
    endfunction

    function [5:0] penalty_points;
        input [3:0] kind;
        input       double_score;
        reg [5:0] points;
        begin
            points = {1'b0,base_points(kind)};
            if (double_score)
                points = points << 1;
            penalty_points = points;
        end
    endfunction

    function [1:0] bonus_from_roll;
        input [1:0] roll;
        begin
            case (roll)
                2'd0: bonus_from_roll = `CF_BONUS_10;
                2'd1: bonus_from_roll = `CF_BONUS_20;
                default: bonus_from_roll = `CF_BONUS_50;
            endcase
        end
    endfunction

    function [3:0] normal_drop_kind;
        input [4:0] roll;
        begin
            case (roll)
                5'd0, 5'd1, 5'd2, 5'd3, 5'd4,
                5'd5, 5'd6, 5'd7, 5'd8, 5'd9:
                    normal_drop_kind = `CF_DROP_PLUS1;
                5'd10, 5'd11, 5'd12, 5'd13, 5'd14, 5'd15:
                    normal_drop_kind = `CF_DROP_PLUS3;
                5'd16, 5'd17:
                    normal_drop_kind = `CF_DROP_PLUS5;
                5'd18, 5'd19, 5'd20, 5'd21:
                    normal_drop_kind = `CF_DROP_MINUS3;
                5'd22, 5'd23:
                    normal_drop_kind = `CF_DROP_MINUS5;
                5'd24, 5'd25, 5'd26:
                    normal_drop_kind = `CF_DROP_TIME;
                5'd27:
                    normal_drop_kind = `CF_DROP_LETTER;
                5'd28:
                    normal_drop_kind = `CF_DROP_PLUS1;
                default: // 29..31 = 9.375%, matching the source's 10%.
                    normal_drop_kind = `CF_DROP_CHARGE;
            endcase
        end
    endfunction

    // Immediate character recovery is evaluated before the same-frame match
    // clock and flood rise.  These helpers let SUPPLY/SYSTEM rescue the last
    // second or a just-reached water threshold without conflicting NBAs.
    function [6:0] role_time_after;
        input [6:0] current_time;
        input       supply_now;
        input       system_now;
        input       second_elapsed;
        reg [7:0] adjusted;
        begin
            adjusted = {1'b0,current_time};
            if (supply_now)
                adjusted = adjusted + 8'd5;
            else if (system_now)
                adjusted = adjusted + 8'd3;
            if (adjusted > 8'd99)
                adjusted = 8'd99;
            if (second_elapsed && adjusted != 0)
                adjusted = adjusted - 1'b1;
            role_time_after = adjusted[6:0];
        end
    endfunction

    function [6:0] role_water_after;
        input [6:0] current_water;
        input       supply_now;
        input       system_now;
        input       flood_rise_now;
        reg [7:0] adjusted;
        begin
            adjusted = {1'b0,current_water};
            if (supply_now) begin
                if (adjusted > 8'd32)
                    adjusted = adjusted - 8'd32;
                else
                    adjusted = 8'd0;
            end else if (system_now) begin
                if (adjusted > 8'd16)
                    adjusted = adjusted - 8'd16;
                else
                    adjusted = 8'd0;
            end
            if (flood_rise_now && adjusted < 8'd127)
                adjusted = adjusted + 1'b1;
            role_water_after = adjusted[6:0];
        end
    endfunction

    wire role_action_fire = state == `CF_STATE_PLAY &&
                            action_event && skill_cooldown == 0;
    wire role_supply_fire = role_action_fire && selected_player == 3'd1;
    wire role_system_fire = role_action_fire && selected_player == 3'd4;
    wire role_recovery_fire = role_supply_fire || role_system_fire;
    wire flood_rise_now = flood_active && frame_id[3:0] == 4'd15;
    wire [6:0] recovered_time = role_time_after(
        time_left, role_supply_fire, role_system_fire,
        second_counter == 6'd59);
    wire [6:0] recovered_water = role_water_after(
        water_level, role_supply_fire, role_system_fire, flood_rise_now);
    wire terminal_time_now = second_counter == 6'd59 &&
                             recovered_time == 7'd0;
    wire terminal_flood_now = flood_rise_now &&
                              recovered_water >= `CF_WATER_HIT_LEVEL;

    task clear_drops;
        begin
            // Invalid slots are ignored and every field is overwritten when
            // reused.  Clearing only the valid bitmap avoids synthesizing a
            // wide multi-slot reset path during PK/state transitions.
            drop_valid <= {`CF_DROP_SLOTS{1'b0}};
        end
    endtask

    task start_run;
        begin
            state <= `CF_STATE_PLAY;
            frame_id <= 16'd0;
            player_x <= 9'd148;
            time_left <= 7'd60;
            score <= 20'd0;
            quiz_index <= 3'd0;
            quiz_choice <= 1'b0;
            quiz_correct_side <= 1'b0;
            quiz_ready <= 1'b0;
            last_answer_correct <= 1'b0;
            kick_timer <= 6'd0;
            effect_kind <= `CF_EFFECT_THROW_IN;
            effect_timer <= 10'd0;
            effect_prompt_timer <= 7'd0;
            water_level <= 7'd0;
            flood_active <= 1'b0;
            letter_mask <= 6'd0;
            easter_complete <= 1'b0;
            next_letter <= 3'd0;
            skill_cooldown <= 10'd0;
            skill_timer <= 10'd0;
            skill_flash <= 6'd0;
            skill_charge <= 3'd0;
            roulette_flash <= 6'd0;
            combo_count <= 8'd0;
            combo_bonus <= `CF_BONUS_NONE;
            combo_progress <= 4'd0;
            combo_flash <= 6'd0;
            reward_spin_count <= 4'd0;
            reward_spin_inflight <= 1'b0;
            lightning_quiz_pending <= 1'b0;
            lightning_finalize <= 1'b0;
            score_op_pending <= 1'b0;
            score_op_add <= 1'b0;
            score_op_amount <= 6'd0;
            score_op_quiz_eligible <= 1'b0;
            score_op_lightning <= 1'b0;
            collect_flash <= 5'd0;
            hit_flash <= 5'd0;
            second_counter <= 6'd0;
            spawn_counter <= 6'd6;
            next_pk_score <= 20'd10;
            good_effect_cursor <= 2'd0;
            bad_effect_toggle <= 1'b0;
            resume_timed_effect <= 1'b0;
            saved_effect_kind <= `CF_EFFECT_THROW_IN;
            saved_effect_timer <= 10'd0;
            flood_spawn_phase <= 2'd0;
            lfsr <= {frame_id[7:0] ^ 8'hA7, 8'h5D};
            scan_active <= 1'b0;
            scan_spawn_pending <= 1'b0;
            scan_spawn_done <= 1'b0;
            scan_effect_active <= 1'b0;
            effect_sweep_mode <= 2'd0;
            drop_rising <= {`CF_DROP_SLOTS{1'b0}};
            clear_drops();
        end
    endtask

    task return_to_select;
        begin
            state <= `CF_STATE_SELECT;
            quiz_ready <= 1'b0;
            time_left <= 7'd60;
            kick_timer <= 6'd0;
            effect_timer <= 10'd0;
            effect_prompt_timer <= 7'd0;
            water_level <= 7'd0;
            flood_active <= 1'b0;
            skill_cooldown <= 10'd0;
            skill_timer <= 10'd0;
            skill_flash <= 6'd0;
            skill_charge <= 3'd0;
            roulette_flash <= 6'd0;
            combo_count <= 8'd0;
            combo_bonus <= `CF_BONUS_NONE;
            combo_progress <= 4'd0;
            combo_flash <= 6'd0;
            reward_spin_count <= 4'd0;
            reward_spin_inflight <= 1'b0;
            lightning_quiz_pending <= 1'b0;
            lightning_finalize <= 1'b0;
            score_op_pending <= 1'b0;
            score_op_add <= 1'b0;
            score_op_amount <= 6'd0;
            score_op_quiz_eligible <= 1'b0;
            score_op_lightning <= 1'b0;
            scan_active <= 1'b0;
            scan_spawn_pending <= 1'b0;
            scan_effect_active <= 1'b0;
            effect_sweep_mode <= 2'd0;
            resume_timed_effect <= 1'b0;
            saved_effect_timer <= 10'd0;
            drop_rising <= {`CF_DROP_SLOTS{1'b0}};
            clear_drops();
        end
    endtask

    task record_score;
        input [19:0] final_score;
        begin
            if (final_score != 0) begin
                if (final_score > high_score) begin
                    rank3_score <= rank2_score;
                    rank2_score <= high_score;
                    high_score <= final_score;
                end else if (final_score > rank2_score) begin
                    rank3_score <= rank2_score;
                    rank2_score <= final_score;
                end else if (final_score > rank3_score) begin
                    rank3_score <= final_score;
                end
            end
        end
    endtask

    integer reset_index;
    always @(posedge clk) begin
        if (!resetn) begin
            state <= `CF_STATE_SELECT;
            frame_id <= 16'd0;
            player_x <= 9'd148;
            selected_player <= 3'd0;
            time_left <= 7'd60;
            score <= 20'd0;
            high_score <= 20'd0;
            rank2_score <= 20'd0;
            rank3_score <= 20'd0;
            quiz_index <= 3'd0;
            quiz_choice <= 1'b0;
            quiz_correct_side <= 1'b0;
            last_answer_correct <= 1'b0;
            kick_timer <= 6'd0;
            effect_kind <= `CF_EFFECT_THROW_IN;
            effect_timer <= 10'd0;
            water_level <= 7'd0;
            flood_active <= 1'b0;
            letter_mask <= 6'd0;
            easter_complete <= 1'b0;
            skill_cooldown <= 10'd0;
            skill_timer <= 10'd0;
            skill_flash <= 6'd0;
            skill_charge <= 3'd0;
            roulette_flash <= 6'd0;
            combo_count <= 8'd0;
            combo_bonus <= `CF_BONUS_NONE;
            combo_progress <= 4'd0;
            combo_flash <= 6'd0;
            collect_flash <= 5'd0;
            hit_flash <= 5'd0;
            drop_valid <= {`CF_DROP_SLOTS{1'b0}};
            drop_rising <= {`CF_DROP_SLOTS{1'b0}};
            for (reset_index = 0; reset_index < `CF_DROP_SLOTS;
                 reset_index = reset_index + 1) begin
                drop_x[reset_index] <= 9'd0;
                drop_y[reset_index] <= 8'd0;
                drop_type[reset_index] <= `CF_DROP_PLUS1;
                drop_letter[reset_index] <= 3'd0;
                drop_bounced[reset_index] <= 1'b0;
            end
            prev_left <= 1'b0;
            prev_right <= 1'b0;
            prev_action <= 1'b0;
            prev_kick <= 1'b0;
            prev_menu <= 1'b0;
            left_pending <= 1'b0;
            right_pending <= 1'b0;
            action_pending <= 1'b0;
            kick_pending <= 1'b0;
            menu_pending <= 1'b0;
            quiz_ready <= 1'b0;
            lfsr <= 16'hA75D;
            second_counter <= 6'd0;
            spawn_counter <= 6'd6;
            next_pk_score <= 20'd10;
            effect_prompt_timer <= 7'd0;
            good_effect_cursor <= 2'd0;
            bad_effect_toggle <= 1'b0;
            resume_timed_effect <= 1'b0;
            saved_effect_kind <= `CF_EFFECT_THROW_IN;
            saved_effect_timer <= 10'd0;
            flood_spawn_phase <= 2'd0;
            next_letter <= 3'd0;
            reward_spin_count <= 4'd0;
            reward_spin_inflight <= 1'b0;
            lightning_quiz_pending <= 1'b0;
            lightning_finalize <= 1'b0;
            score_op_pending <= 1'b0;
            score_op_add <= 1'b0;
            score_op_amount <= 6'd0;
            score_op_quiz_eligible <= 1'b0;
            score_op_lightning <= 1'b0;
            scan_active <= 1'b0;
            scan_index <= 3'd0;
            scan_spawn_pending <= 1'b0;
            scan_spawn_done <= 1'b0;
            scan_effect_active <= 1'b0;
            scan_effect_kind <= `CF_EFFECT_THROW_IN;
            effect_sweep_mode <= 2'd0;
            effect_sweep_index <= 3'd0;
        end else begin
            prev_left <= btn_left;
            prev_right <= btn_right;
            prev_action <= btn_action;
            prev_kick <= btn_kick;
            prev_menu <= btn_menu;

            if (left_rise)
                left_pending <= 1'b1;
            if (right_rise)
                right_pending <= 1'b1;
            if (action_rise)
                action_pending <= 1'b1;
            if (kick_rise)
                kick_pending <= 1'b1;
            if (menu_rise)
                menu_pending <= 1'b1;

            // A correct PK can queue one free spin.  Normal charge-triggered
            // spins consume the meter only after a skill has actually been
            // selected, so rejected random nibbles cannot lose progress.
            if (skill_force_start) begin
                reward_spin_count <= reward_spin_count - 1'b1;
                reward_spin_inflight <= 1'b1;
            end
            if (skill_start) begin
                roulette_flash <= 6'd30;
                if (reward_spin_inflight)
                    reward_spin_inflight <= 1'b0;
                else
                    skill_charge <= 3'd0;
            end
            if (lightning_start && state == `CF_STATE_PLAY) begin
                effect_sweep_mode <= 2'd3;
                effect_sweep_index <= 3'd0;
                lightning_quiz_pending <= 1'b0;
                lightning_finalize <= 1'b0;
                scan_active <= 1'b0;
            end

            if (frame_tick) begin
                left_pending <= 1'b0;
                right_pending <= 1'b0;
                action_pending <= 1'b0;
                kick_pending <= 1'b0;
                menu_pending <= 1'b0;
                frame_id <= frame_id + 1'b1;
                scan_active <= 1'b0;
                scan_index <= 3'd0;
                scan_spawn_pending <= 1'b0;
                scan_spawn_done <= 1'b0;
                scan_effect_active <= 1'b0;

                if (collect_flash != 0)
                    collect_flash <= collect_flash - 1'b1;
                if (hit_flash != 0)
                    hit_flash <= hit_flash - 1'b1;
                if (state == `CF_STATE_PLAY && roulette_flash != 0)
                    roulette_flash <= roulette_flash - 1'b1;
                if (state == `CF_STATE_PLAY && combo_flash != 0)
                    combo_flash <= combo_flash - 1'b1;

                case (state)
                    `CF_STATE_SELECT: begin
                        if (left_event && !right_event) begin
                            if (selected_player == 0)
                                selected_player <= 3'd4;
                            else
                                selected_player <= selected_player - 1'b1;
                        end else if (right_event && !left_event) begin
                            if (selected_player == 3'd4)
                                selected_player <= 3'd0;
                            else
                                selected_player <= selected_player + 1'b1;
                        end
                        if (action_event)
                            start_run();
                    end

                    `CF_STATE_PLAY: begin
                        scan_active <= 1'b1;
                        scan_index <= 3'd0;
                        scan_spawn_done <= 1'b0;
                        scan_effect_active <= effect_timer != 0;
                        scan_effect_kind <= effect_kind;
                        lfsr <= {lfsr[14:0],
                                 lfsr[15] ^ lfsr[13] ^
                                 lfsr[12] ^ lfsr[10]};

                        if (btn_left && !btn_right) begin
                            if (player_x > `CF_PLAYER_X_MIN +
                                           player_step - 1'b1)
                                player_x <= player_x - player_step;
                            else if (player_x > `CF_PLAYER_X_MIN)
                                player_x <= `CF_PLAYER_X_MIN;
                            else if (effect_timer != 0 &&
                                     effect_kind ==
                                     `CF_EFFECT_THROW_IN ||
                                     skill_portal_on)
                                player_x <= `CF_PLAYER_X_MAX;
                            else
                                player_x <= `CF_PLAYER_X_MIN;
                        end else if (btn_right && !btn_left) begin
                            if (player_x < `CF_PLAYER_X_MAX -
                                           player_step + 1'b1)
                                player_x <= player_x + player_step;
                            else if (player_x < `CF_PLAYER_X_MAX)
                                player_x <= `CF_PLAYER_X_MAX;
                            else if (skill_portal_on)
                                player_x <= `CF_PLAYER_X_MIN;
                            else
                                player_x <= `CF_PLAYER_X_MAX;
                        end

                        if (spawn_counter == 0) begin
                            scan_spawn_pending <= 1'b1;
                            if (skill_star_on)
                                spawn_counter <= 6'd7;
                            else
                                spawn_counter <= 6'd15 +
                                                 {1'b0,lfsr[4:0]};
                        end else begin
                            spawn_counter <= spawn_counter - 1'b1;
                        end

                        if (second_counter == 6'd59) begin
                            second_counter <= 6'd0;
                            time_left <= recovered_time;
                            if (terminal_time_now) begin
                                time_left <= 7'd0;
                                state <= `CF_STATE_OVER;
                                scan_active <= 1'b0;
                                flood_active <= 1'b0;
                                clear_drops();
                                record_score(score);
                            end
                        end else begin
                            second_counter <= second_counter + 1'b1;
                        end

                        if (effect_timer != 0) begin
                            if (effect_timer == 10'd1) begin
                                effect_timer <= 10'd0;
                            end else begin
                                effect_timer <= effect_timer - 1'b1;
                            end
                        end

                        if (flood_rise_now) begin
                            water_level <= recovered_water;
                            if (terminal_flood_now) begin
                                state <= `CF_STATE_OVER;
                                scan_active <= 1'b0;
                                flood_active <= 1'b0;
                                clear_drops();
                                record_score(score);
                            end
                        end

                        // ACTION is reserved for the selected player's own
                        // skill.  The charge meter starts the independent
                        // eleven-skill roulette automatically.
                        if (role_action_fire && !terminal_time_now &&
                            !terminal_flood_now) begin
                            skill_cooldown <= SKILL_COOLDOWN_FRAMES;
                            skill_flash <= SKILL_FLASH_FRAMES;
                            case (selected_player)
                                3'd0: begin // QUALITY GUARD
                                    skill_timer <= SKILL_GUARD_FRAMES;
                                end
                                3'd1: begin // SUPPLY SUPPORT
                                    skill_timer <= 10'd0;
                                    time_left <= recovered_time;
                                    water_level <= recovered_water;
                                end
                                3'd2: begin // YIELD BOOST
                                    skill_timer <= SKILL_BOOST_FRAMES;
                                end
                                3'd3: begin // INNOVATION BURST
                                    skill_timer <= SKILL_BOOST_FRAMES;
                                end
                                default: begin // SYSTEM INTEGRATION
                                    skill_timer <= 10'd0;
                                    time_left <= recovered_time;
                                    water_level <= recovered_water;
                                    effect_sweep_mode <= 2'd1;
                                    effect_sweep_index <= 3'd0;
                                end
                            endcase
                        end else begin
                            if (skill_cooldown != 0)
                                skill_cooldown <= skill_cooldown - 1'b1;
                            if (skill_timer != 0)
                                skill_timer <= skill_timer - 1'b1;
                            if (skill_flash != 0)
                                skill_flash <= skill_flash - 1'b1;
                        end

                        if (menu_event)
                            return_to_select();
                    end

                    `CF_STATE_QUIZ: begin
                        if (menu_event) begin
                            return_to_select();
                        end else if (!quiz_ready) begin
                            // Discard movement/confirm edges that crossed the
                            // asynchronous PLAY-to-QUIZ scan transition.
                            quiz_ready <= 1'b1;
                            left_pending <= 1'b0;
                            right_pending <= 1'b0;
                            action_pending <= 1'b0;
                            kick_pending <= 1'b0;
                        end else begin
                            if (left_event && !right_event)
                                quiz_choice <= 1'b0;
                            else if (right_event && !left_event)
                                quiz_choice <= 1'b1;

                            if (kick_event) begin
                                state <= `CF_STATE_KICK;
                                kick_timer <= 6'd30;
                            end
                        end
                    end

                    `CF_STATE_KICK: begin
                        if (menu_event) begin
                            return_to_select();
                        end else if (kick_timer > 6'd1) begin
                            kick_timer <= kick_timer - 1'b1;
                        end else begin
                            kick_timer <= 6'd0;
                            answer_correct_work =
                                quiz_choice == quiz_correct_side;
                            last_answer_correct <= answer_correct_work;

                            if (answer_correct_work) begin
                                if (reward_spin_count != 4'd15)
                                    reward_spin_count <=
                                        reward_spin_count + 1'b1;
                                chosen_effect_work =
                                    {1'b0,good_effect_cursor};
                                if (good_effect_cursor == 2'd3)
                                    good_effect_cursor <= 2'd0;
                                else
                                    good_effect_cursor <=
                                        good_effect_cursor + 1'b1;
                            end else begin
                                chosen_effect_work = bad_effect_toggle ?
                                    `CF_EFFECT_RED_CARD :
                                    `CF_EFFECT_FLOOD;
                                bad_effect_toggle <= ~bad_effect_toggle;
                            end

                            effect_kind <= chosen_effect_work;
                            if ((chosen_effect_work ==
                                 `CF_EFFECT_VAR_REVERSAL ||
                                 chosen_effect_work ==
                                 `CF_EFFECT_FLOOD) &&
                                effect_timer != 0) begin
                                saved_effect_kind <= effect_kind;
                                saved_effect_timer <= effect_timer;
                                resume_timed_effect <= 1'b1;
                            end else begin
                                resume_timed_effect <= 1'b0;
                            end
                            case (chosen_effect_work)
                                `CF_EFFECT_VAR_REVERSAL,
                                `CF_EFFECT_FLOOD:
                                    effect_timer <= 10'd0;
                                `CF_EFFECT_RED_CARD:
                                    effect_timer <= EFFECT_SIX_SECONDS;
                                default:
                                    effect_timer <= EFFECT_EIGHT_SECONDS;
                            endcase
                            if (chosen_effect_work == `CF_EFFECT_FLOOD) begin
                                flood_active <= 1'b1;
                                flood_spawn_phase <= 2'd0;
                            end
                            if (chosen_effect_work ==
                                `CF_EFFECT_VAR_REVERSAL) begin
                                effect_sweep_mode <= 2'd1;
                                effect_sweep_index <= 3'd0;
                            end else if (chosen_effect_work ==
                                         `CF_EFFECT_RED_CARD) begin
                                effect_sweep_mode <= 2'd2;
                                effect_sweep_index <= 3'd0;
                            end

                            state <= `CF_STATE_EFFECT;
                            effect_prompt_timer <= EFFECT_PROMPT_FRAMES;
                            if (quiz_index == 3'd4)
                                quiz_index <= 3'd0;
                            else
                                quiz_index <= quiz_index + 1'b1;
                        end
                    end

                    `CF_STATE_EFFECT: begin
                        if (menu_event) begin
                            return_to_select();
                        end else if (effect_prompt_timer > 7'd1) begin
                            effect_prompt_timer <= effect_prompt_timer - 1'b1;
                        end else begin
                            effect_prompt_timer <= 7'd0;
                            state <= `CF_STATE_PLAY;
                            spawn_counter <= 6'd4;
                            if (resume_timed_effect) begin
                                effect_kind <= saved_effect_kind;
                                effect_timer <= saved_effect_timer;
                                resume_timed_effect <= 1'b0;
                            end
                        end
                    end

                    default: begin // CF_STATE_OVER
                        if (menu_event || action_event || kick_event)
                            return_to_select();
                    end
                endcase
            end else if (lightning_start) begin
                // The top-level Lightning start assignments take ownership of
                // this clock.  Do not let a stale scan/effect mode process one
                // slot before the new sequential sweep begins.
            end else if (score_op_pending) begin
                if (score_op_add) begin
                    score_work = score + score_op_amount;
                end else if (score > score_op_amount) begin
                    score_work = score - score_op_amount;
                end else begin
                    score_work = 20'd0;
                end
                score <= score_work;
                score_op_pending <= 1'b0;

                if (score_op_quiz_eligible &&
                    score_work >= next_pk_score) begin
                    if (score_op_lightning) begin
                        lightning_quiz_pending <= 1'b1;
                    end else begin
                        next_pk_score <= next_pk_score + 20'd10;
                        state <= `CF_STATE_QUIZ;
                        quiz_choice <= 1'b0;
                        quiz_correct_side <= quiz_index[0];
                        quiz_ready <= 1'b0;
                        left_pending <= 1'b0;
                        right_pending <= 1'b0;
                        action_pending <= 1'b0;
                        kick_pending <= 1'b0;
                        scan_active <= 1'b0;
                        scan_spawn_pending <= 1'b0;
                        clear_drops();
                    end
                end
            end else if (effect_sweep_mode != 0) begin
                if (effect_sweep_mode == 2'd3 &&
                    lightning_finalize) begin
                    effect_sweep_mode <= 2'd0;
                    effect_sweep_index <= 3'd0;
                    lightning_finalize <= 1'b0;
                    if (lightning_quiz_pending) begin
                        next_pk_score <= next_pk_score + 20'd10;
                        state <= `CF_STATE_QUIZ;
                        quiz_choice <= 1'b0;
                        quiz_correct_side <= quiz_index[0];
                        quiz_ready <= 1'b0;
                        left_pending <= 1'b0;
                        right_pending <= 1'b0;
                        action_pending <= 1'b0;
                        kick_pending <= 1'b0;
                        scan_active <= 1'b0;
                        scan_spawn_pending <= 1'b0;
                        clear_drops();
                    end
                    lightning_quiz_pending <= 1'b0;
                end else begin
                    if (effect_sweep_mode == 2'd3) begin
                        if (drop_valid[effect_sweep_index] &&
                            is_positive_drop(
                                drop_type[effect_sweep_index])) begin
                            score_op_pending <= 1'b1;
                            score_op_add <= 1'b1;
                            score_op_amount <= positive_award(
                                drop_type[effect_sweep_index],
                                skill_timer != 0 &&
                                    selected_player == 3'd3, 1'b0,
                                combo_bonus);
                            score_op_quiz_eligible <= 1'b1;
                            score_op_lightning <= 1'b1;
                            drop_valid[effect_sweep_index] <= 1'b0;
                            drop_bounced[effect_sweep_index] <= 1'b0;
                            drop_rising[effect_sweep_index] <= 1'b0;
                            collect_flash <= 5'd12;
                            if (combo_count != 8'hFF)
                                combo_count <= combo_count + 1'b1;
                            if (combo_progress == 4'd9) begin
                                combo_progress <= 4'd0;
                                combo_bonus <= bonus_from_roll(
                                    lfsr[1:0]);
                                combo_flash <= 6'd30;
                            end else begin
                                combo_progress <= combo_progress + 1'b1;
                            end
                        end
                    end else if (effect_sweep_mode == 2'd1) begin
                        if (drop_valid[effect_sweep_index] &&
                            is_bad_drop(
                                drop_type[effect_sweep_index])) begin
                            drop_valid[effect_sweep_index] <= 1'b0;
                            drop_bounced[effect_sweep_index] <= 1'b0;
                            drop_rising[effect_sweep_index] <= 1'b0;
                        end
                    end else if (drop_valid[effect_sweep_index]) begin
                        drop_type[effect_sweep_index] <=
                            `CF_DROP_RED_CARD;
                        drop_bounced[effect_sweep_index] <= 1'b0;
                        drop_rising[effect_sweep_index] <= 1'b0;
                    end

                    if (effect_sweep_index == 3'd7) begin
                        if (effect_sweep_mode == 2'd3)
                            lightning_finalize <= 1'b1;
                        else begin
                            effect_sweep_mode <= 2'd0;
                            effect_sweep_index <= 3'd0;
                        end
                    end else begin
                        effect_sweep_index <= effect_sweep_index + 1'b1;
                    end
                end
            end else if (scan_active) begin
                if (state != `CF_STATE_PLAY) begin
                    scan_active <= 1'b0;
                end else begin
                    if (drop_valid[scan_index]) begin
                        slot_x_work = {1'b0,drop_x[scan_index]};
                        slot_y_work = {1'b0,drop_y[scan_index]};
                        slot_kind_work = drop_type[scan_index];

                        if (scan_effect_active &&
                            scan_effect_kind == `CF_EFFECT_RED_CARD) begin
                            slot_kind_work = `CF_DROP_RED_CARD;
                            drop_type[scan_index] <= `CF_DROP_RED_CARD;
                            drop_bounced[scan_index] <= 1'b0;
                            drop_rising[scan_index] <= 1'b0;
                        end

                        if (drop_rising[scan_index]) begin
                            if (slot_y_work <= 9'd100) begin
                                drop_rising[scan_index] <= 1'b0;
                                slot_y_work = slot_y_work + 9'd2;
                            end else begin
                                slot_y_work = slot_y_work - 9'd2;
                            end
                        end else if (skill_slow_on) begin
                            slot_y_work = slot_y_work + 9'd1;
                        end else if (!(scan_effect_active &&
                                      scan_effect_kind ==
                                          `CF_EFFECT_VAR_SLOW &&
                                      frame_id[0])) begin
                            slot_y_work = slot_y_work + 9'd2;
                        end

                        drop_x[scan_index] <= slot_x_work[8:0];
                        drop_y[scan_index] <= slot_y_work[7:0];

                        if (slot_x_work + 10'd8 +
                                (skill_magnet_on ? 10'd8 : 10'd0) >
                                {1'b0,player_x} &&
                            {1'b0,player_x} + 10'd24 +
                                (skill_magnet_on ? 10'd8 : 10'd0) >
                                slot_x_work &&
                            slot_y_work + 9'd8 >
                                {1'b0,`CF_PLAYER_Y} &&
                            {1'b0,`CF_PLAYER_Y} + 9'd32 >
                                slot_y_work) begin
                            if (is_bad_drop(slot_kind_work) &&
                                skill_timer != 0 &&
                                selected_player == 3'd0) begin
                                // QUALITY GUARD owns the first bad collision,
                                // ahead of goal-frame bounce and both roulette
                                // protection skills.
                                drop_valid[scan_index] <= 1'b0;
                                drop_bounced[scan_index] <= 1'b0;
                                drop_rising[scan_index] <= 1'b0;
                                skill_timer <= 10'd0;
                                collect_flash <= 5'd12;
                            end else if (is_bad_drop(slot_kind_work) &&
                                scan_effect_active &&
                                scan_effect_kind ==
                                    `CF_EFFECT_GOAL_FRAME &&
                                !drop_bounced[scan_index]) begin
                                drop_y[scan_index] <= 8'd138;
                                drop_bounced[scan_index] <= 1'b1;
                                drop_rising[scan_index] <= 1'b0;
                                hit_flash <= 5'd10;
                            end else begin
                                drop_valid[scan_index] <= 1'b0;
                                drop_bounced[scan_index] <= 1'b0;
                                drop_rising[scan_index] <= 1'b0;
                                case (slot_kind_work)
                                    `CF_DROP_PLUS1,
                                    `CF_DROP_PLUS3,
                                    `CF_DROP_PLUS5: begin
                                        score_op_pending <= 1'b1;
                                        score_op_add <= 1'b1;
                                        score_op_amount <= positive_award(
                                            slot_kind_work,
                                            skill_timer != 0 &&
                                                selected_player == 3'd3,
                                            skill_double_on,
                                            combo_bonus);
                                        score_op_quiz_eligible <= 1'b1;
                                        score_op_lightning <= 1'b0;
                                        collect_flash <= 5'd12;
                                        if (combo_count != 8'hFF)
                                            combo_count <=
                                                combo_count + 1'b1;
                                        if (combo_progress == 4'd9) begin
                                            combo_progress <= 4'd0;
                                            combo_bonus <= bonus_from_roll(
                                                lfsr[1:0]);
                                            combo_flash <= 6'd30;
                                        end else begin
                                            combo_progress <=
                                                combo_progress + 1'b1;
                                        end
                                    end
                                    `CF_DROP_MINUS3,
                                    `CF_DROP_MINUS5,
                                    `CF_DROP_RED_CARD: begin
                                        if (skill_shield_on) begin
                                            score_op_pending <= 1'b1;
                                            score_op_add <= 1'b1;
                                            score_op_amount <=
                                                with_combo_bonus(
                                                    base_points(
                                                        slot_kind_work),
                                                    combo_bonus);
                                            score_op_quiz_eligible <= 1'b1;
                                            score_op_lightning <= 1'b0;
                                        end else if (!skill_guard_on) begin
                                            score_op_pending <= 1'b1;
                                            score_op_add <= 1'b0;
                                            score_op_amount <=
                                                penalty_points(
                                                    slot_kind_work,
                                                    skill_double_on);
                                            score_op_quiz_eligible <= 1'b0;
                                            score_op_lightning <= 1'b0;
                                        end
                                        combo_count <= 8'd0;
                                        combo_bonus <= `CF_BONUS_NONE;
                                        combo_progress <= 4'd0;
                                        if (combo_count != 0 ||
                                            combo_bonus != `CF_BONUS_NONE)
                                            combo_flash <= 6'd20;
                                        if (slot_kind_work ==
                                            `CF_DROP_RED_CARD)
                                            hit_flash <= 5'd18;
                                        else
                                            hit_flash <= 5'd14;
                                    end
                                    `CF_DROP_TIME: begin
                                        if (time_left > 7'd94)
                                            time_left <= 7'd99;
                                        else
                                            time_left <= time_left + 7'd5;
                                        collect_flash <= 5'd12;
                                    end
                                    `CF_DROP_LETTER: begin
                                        if (!easter_complete &&
                                            drop_letter[scan_index] ==
                                            next_letter) begin
                                            letter_mask[next_letter] <= 1'b1;
                                            if (next_letter == 3'd5) begin
                                                easter_complete <= 1'b1;
                                            end else begin
                                                next_letter <=
                                                    next_letter + 1'b1;
                                            end
                                        end
                                        collect_flash <= 5'd12;
                                    end
                                    `CF_DROP_SPONGE: begin
                                        if (water_level > 7'd32)
                                            water_level <=
                                                water_level - 7'd32;
                                        else
                                            water_level <= 7'd0;
                                        collect_flash <= 5'd12;
                                    end
                                    `CF_DROP_CHARGE: begin
                                        if (skill_charge <
                                            `CF_SKILL_CHARGE_MAX)
                                            skill_charge <=
                                                skill_charge + 1'b1;
                                        collect_flash <= 5'd12;
                                    end
                                    default: begin end
                                endcase
                            end
                        end else if (slot_y_work >= 9'd230) begin
                            if (skill_trampoline_on &&
                                !drop_bounced[scan_index]) begin
                                drop_y[scan_index] <= 8'd228;
                                drop_bounced[scan_index] <= 1'b1;
                                drop_rising[scan_index] <= 1'b1;
                                hit_flash <= 5'd10;
                            end else begin
                                drop_valid[scan_index] <= 1'b0;
                                drop_bounced[scan_index] <= 1'b0;
                                drop_rising[scan_index] <= 1'b0;
                                // A positive final miss breaks the streak.
                                // The first Trampoline landing above does not.
                                if (is_positive_drop(slot_kind_work)) begin
                                    combo_count <= 8'd0;
                                    combo_bonus <= `CF_BONUS_NONE;
                                    combo_progress <= 4'd0;
                                    if (combo_count != 0 ||
                                        combo_bonus != `CF_BONUS_NONE)
                                        combo_flash <= 6'd20;
                                end
                            end
                        end
                    end else if (scan_spawn_pending &&
                                 !scan_spawn_done) begin
                        scan_spawn_done <= 1'b1;
                        drop_valid[scan_index] <= 1'b1;
                        drop_bounced[scan_index] <= 1'b0;
                        drop_rising[scan_index] <= 1'b0;
                        drop_letter[scan_index] <= next_letter;

                        drop_x[scan_index] <=
                            9'd16 + {lfsr[6:0],1'b0};
                        drop_y[scan_index] <=
                            8'd8 + {4'd0,lfsr[3:0]};

                        if (scan_effect_active &&
                            scan_effect_kind == `CF_EFFECT_RED_CARD) begin
                            drop_type[scan_index] <= `CF_DROP_RED_CARD;
                        end else if (flood_active &&
                                     flood_spawn_phase == 0) begin
                            drop_type[scan_index] <= `CF_DROP_SPONGE;
                            flood_spawn_phase <= 2'd2;
                        end else begin
                            if (flood_active && flood_spawn_phase != 0)
                                flood_spawn_phase <=
                                    flood_spawn_phase - 1'b1;
                            slot_kind_work = normal_drop_kind(lfsr[12:8]);
                            if (skill_timer != 0 &&
                                selected_player == 3'd2 &&
                                (slot_kind_work == `CF_DROP_MINUS3 ||
                                 slot_kind_work == `CF_DROP_MINUS5))
                                slot_kind_work = `CF_DROP_PLUS1;
                            if (slot_kind_work == `CF_DROP_LETTER &&
                                easter_complete)
                                slot_kind_work = `CF_DROP_PLUS3;
                            if (skill_gambler_on &&
                                slot_kind_work == `CF_DROP_PLUS1) begin
                                case (lfsr[14:13])
                                    2'd0:
                                        slot_kind_work = `CF_DROP_PLUS3;
                                    2'd1:
                                        slot_kind_work = `CF_DROP_PLUS5;
                                    default:
                                        slot_kind_work = `CF_DROP_MINUS5;
                                endcase
                            end
                            drop_type[scan_index] <= slot_kind_work;
                        end
                    end

                    if (scan_index == 3'd7) begin
                        scan_active <= 1'b0;
                        scan_index <= 3'd0;
                        scan_spawn_pending <= 1'b0;
                    end else begin
                        scan_index <= scan_index + 1'b1;
                    end
                end
            end
        end
    end
endmodule
