`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module skill_combo_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg frame_tick = 1'b0;
    reg btn_left = 1'b0;
    reg btn_right = 1'b0;
    reg btn_action = 1'b0;
    reg btn_kick = 1'b0;
    reg btn_menu = 1'b0;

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
    wire [2:0] skill_charge;
    wire roulette_on;
    wire [3:0] roulette_candidate;
    wire [3:0] active_skill;
    wire [9:0] skill_cooldown;
    wire [9:0] skill_timer;
    wire [5:0] skill_flash;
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

    integer k;
    integer spin_frames;
    reg [1:0] milestone_bonus;
    reg [6:0] time_before;

    always #5 clk = ~clk;

    coinfall_state dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(btn_left),
        .btn_right(btn_right),
        .btn_action(btn_action),
        .btn_kick(btn_kick),
        .btn_menu(btn_menu),
        .state(state),
        .frame_id(frame_id),
        .player_x(player_x),
        .selected_player(selected_player),
        .time_left(time_left),
        .score(score),
        .high_score(high_score),
        .rank2_score(rank2_score),
        .rank3_score(rank3_score),
        .quiz_index(quiz_index),
        .quiz_choice(quiz_choice),
        .quiz_correct_side(quiz_correct_side),
        .last_answer_correct(last_answer_correct),
        .kick_timer(kick_timer),
        .effect_kind(effect_kind),
        .effect_timer(effect_timer),
        .water_level(water_level),
        .flood_active(flood_active),
        .letter_mask(letter_mask),
        .easter_complete(easter_complete),
        .skill_cooldown(skill_cooldown),
        .skill_timer(skill_timer),
        .skill_flash(skill_flash),
        .skill_charge(skill_charge),
        .roulette_on(roulette_on),
        .roulette_candidate(roulette_candidate),
        .active_skill(active_skill),
        .roulette_timer(roulette_timer),
        .roulette_skill_on(roulette_skill_on),
        .roulette_flash(roulette_flash),
        .combo_count(combo_count),
        .combo_bonus(combo_bonus),
        .combo_progress(combo_progress),
        .combo_flash(combo_flash),
        .drop_valid(drop_valid),
        .drop_x_bus(drop_x_bus),
        .drop_y_bus(drop_y_bus),
        .drop_type_bus(drop_type_bus),
        .drop_letter_bus(drop_letter_bus),
        .collect_flash(collect_flash),
        .hit_flash(hit_flash)
    );

    task next_frame;
        begin
            @(negedge clk);
            // Keep random rain out of this focused deterministic regression.
            dut.spawn_counter = 6'd63;
            frame_tick = 1'b1;
            @(negedge clk);
            frame_tick = 1'b0;
            // Eight scan clocks plus margin for state-side bookkeeping.
            repeat (14) @(posedge clk);
        end
    endtask

    task next_frame_with_spawn;
        begin
            @(negedge clk);
            frame_tick = 1'b1;
            @(negedge clk);
            frame_tick = 1'b0;
            repeat (14) @(posedge clk);
        end
    endtask

    task tap_action;
        begin
            @(negedge clk);
            btn_action = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            btn_action = 1'b0;
        end
    endtask

    task tap_menu;
        begin
            @(negedge clk);
            btn_menu = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            btn_menu = 1'b0;
        end
    endtask

    task start_match;
        begin
            tap_action();
            next_frame();
            if (state !== `CF_STATE_PLAY)
                $fatal(1, "ACTION did not start gameplay");
            @(negedge clk);
            // Combo tests must not be interrupted by the normal PK threshold.
            dut.next_pk_score = 20'hFFFFF;
            dut.spawn_counter = 6'd63;
        end
    endtask

    task restart_match;
        begin
            tap_menu();
            next_frame();
            if (state !== `CF_STATE_SELECT)
                $fatal(1, "MENU did not return to player select");
            start_match();
        end
    endtask

    task place_drop;
        input [3:0] kind;
        input [8:0] x;
        input [7:0] y;
        begin
            @(negedge clk);
            dut.drop_valid = {{(`CF_DROP_SLOTS-1){1'b0}},1'b1};
            dut.drop_x[0] = x;
            dut.drop_y[0] = y;
            dut.drop_type[0] = kind;
            dut.drop_letter[0] = 3'd0;
            dut.drop_bounced[0] = 1'b0;
            dut.drop_rising[0] = 1'b0;
            dut.spawn_counter = 6'd63;
        end
    endtask

    task catch_drop;
        input [3:0] kind;
        begin
            place_drop(kind, player_x + 9'd4, `CF_PLAYER_Y - 8'd2);
            next_frame();
        end
    endtask

    task miss_drop;
        input [3:0] kind;
        begin
            place_drop(kind, 9'd8, 8'd228);
            next_frame();
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        resetn = 1'b1;
        repeat (2) @(posedge clk);
        start_match();

        // A positive catch begins the combo.  TIME and five CHARGE pickups are
        // neutral, and the full fifth charge automatically starts the roulette.
        catch_drop(`CF_DROP_PLUS1);
        if (score !== 20'd1 || combo_count !== 8'd1 ||
            combo_progress !== 4'd1 || combo_bonus !== `CF_BONUS_NONE)
            $fatal(1, "first positive catch did not begin combo");

        time_before = time_left;
        catch_drop(`CF_DROP_TIME);
        if (time_left !== time_before + 7'd5 || combo_count !== 8'd1 ||
            combo_progress !== 4'd1 || score !== 20'd1)
            $fatal(1, "TIME pickup changed combo or failed to add time");

        for (k = 0; k < 5; k = k + 1) begin
            catch_drop(`CF_DROP_CHARGE);
            if (combo_count !== 8'd1 || combo_progress !== 4'd1 ||
                score !== 20'd1)
                $fatal(1, "CHARGE pickup changed score/combo");
        end
        if (skill_charge !== `CF_SKILL_CHARGE_MAX || !roulette_on)
            $fatal(1, "full charge did not start automatic roulette");

        spin_frames = 0;
        while (roulette_on && spin_frames < 80) begin
            next_frame();
            spin_frames = spin_frames + 1;
        end
        if (roulette_on || active_skill >= `CF_SKILL_COUNT)
            $fatal(1, "automatic roulette did not choose a valid skill");
        if (skill_charge !== 3'd0 || roulette_flash == 0)
            $fatal(1, "selected skill did not consume full charge");

        // Restart clears the randomly chosen skill so scoring checks below are
        // independent of which valid roulette result was selected.
        restart_match();

        // Two correct PK answers earned while a skill is busy must remain two
        // queued free spins rather than collapsing into one pending bit.
        force dut.u_skill_roulette.active_skill = `CF_SKILL_MAGNET;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_choice = 1'b0;
        dut.quiz_correct_side = 1'b0;
        next_frame();
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_choice = 1'b1;
        dut.quiz_correct_side = 1'b1;
        next_frame();
        if (dut.reward_spin_count !== 4'd2)
            $fatal(1, "multiple correct PK rewards did not queue");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;
        @(negedge clk);
        dut.u_skill_roulette.skill_timer = 8'd0;
        dut.state = `CF_STATE_PLAY;
        dut.effect_timer = 10'd0;
        repeat (3) @(posedge clk);
        #1;
        if (!roulette_on || dut.reward_spin_count !== 4'd1)
            $fatal(1, "queued spin state on=%b count=%0d inflight=%b",
                   roulette_on, dut.reward_spin_count,
                   dut.reward_spin_inflight);
        restart_match();

        for (k = 0; k < 9; k = k + 1)
            catch_drop(`CF_DROP_PLUS1);
        if (score !== 20'd9 || combo_count !== 8'd9 ||
            combo_progress !== 4'd9 || combo_bonus !== `CF_BONUS_NONE)
            $fatal(1, "first nine positive catches counted incorrectly");

        catch_drop(`CF_DROP_PLUS1);
        milestone_bonus = combo_bonus;
        if (score !== 20'd10 || combo_count !== 8'd10 ||
            combo_progress !== 4'd0 ||
            milestone_bonus === `CF_BONUS_NONE || combo_flash == 0)
            $fatal(1, "tenth catch did not reroll one combo bonus");

        // The milestone catch uses the old (none) bonus.  Any visible bonus
        // rounds a one-point award up by one, so catch eleven must add two.
        catch_drop(`CF_DROP_PLUS1);
        if (score !== 20'd12 || combo_count !== 8'd11 ||
            combo_progress !== 4'd1 || combo_bonus !== milestone_bonus)
            $fatal(1, "new combo bonus was not applied on the next catch");

        time_before = time_left;
        catch_drop(`CF_DROP_TIME);
        catch_drop(`CF_DROP_CHARGE);
        if (score !== 20'd12 || combo_count !== 8'd11 ||
            combo_progress !== 4'd1 || combo_bonus !== milestone_bonus ||
            skill_charge !== 3'd1 || time_left !== time_before + 7'd5)
            $fatal(1, "neutral pickups changed an active combo bonus");

        // A positive final miss clears both the streak and its active bonus.
        miss_drop(`CF_DROP_PLUS5);
        if (drop_valid[0] || combo_count !== 8'd0 ||
            combo_progress !== 4'd0 || combo_bonus !== `CF_BONUS_NONE ||
            score !== 20'd12)
            $fatal(1, "final positive miss did not break combo");

        catch_drop(`CF_DROP_PLUS1);
        catch_drop(`CF_DROP_MINUS3);
        if (score !== 20'd10 || combo_count !== 8'd0 ||
            combo_progress !== 4'd0 || combo_bonus !== `CF_BONUS_NONE)
            $fatal(1, "bad catch did not deduct score and reset combo");

        // Trampoline is forced only to make this random skill deterministic.
        // Its first landing must bounce without treating the item as missed.
        catch_drop(`CF_DROP_PLUS1);
        force dut.u_skill_roulette.active_skill = `CF_SKILL_TRAMPOLINE;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        miss_drop(`CF_DROP_PLUS3);
        if (!drop_valid[0] || !dut.drop_bounced[0] ||
            !dut.drop_rising[0] || dut.drop_y[0] !== 8'd228 ||
            combo_count !== 8'd1 || combo_progress !== 4'd1)
            $fatal(1, "first Trampoline bounce incorrectly broke combo");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;
        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};

        // Magnet extends the catch box by eight pixels on each side.  First
        // prove the edge-aligned coin is outside normal reach, then collect it.
        restart_match();
        place_drop(`CF_DROP_PLUS1, player_x + `CF_PLAYER_W,
                   `CF_PLAYER_Y - 8'd2);
        next_frame();
        if (!drop_valid[0] || score !== 20'd0)
            $fatal(1, "normal reach unexpectedly collected Magnet test coin");
        force dut.u_skill_roulette.active_skill = `CF_SKILL_MAGNET;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        next_frame();
        if (drop_valid[0] || score !== 20'd1 || combo_count !== 8'd1)
            $fatal(1, "Magnet did not collect an item beyond normal reach");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Double Score transforms both signs before combo handling.
        restart_match();
        force dut.u_skill_roulette.active_skill = `CF_SKILL_DOUBLE_SCORE;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        catch_drop(`CF_DROP_PLUS3);
        if (score !== 20'd6 || combo_count !== 8'd1)
            $fatal(1, "Double Score did not double a positive award");
        catch_drop(`CF_DROP_MINUS3);
        if (score !== 20'd0 || combo_count !== 8'd0)
            $fatal(1, "Double Score did not double a negative deduction");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // INNOVATION x2 and roulette DOUBLE x2 stack before the combo
        // percentage.  Cover every percentage above the old ten-point range.
        restart_match();
        @(negedge clk);
        dut.selected_player = 3'd3;
        dut.skill_timer = 10'd10;
        dut.combo_bonus = `CF_BONUS_10;
        force dut.u_skill_roulette.active_skill = `CF_SKILL_DOUBLE_SCORE;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        catch_drop(`CF_DROP_PLUS3);
        if (score !== 20'd14 || combo_count !== 8'd1)
            $fatal(1, "x4 +10%% combo rounding was incorrect");
        @(negedge clk);
        dut.score = 20'd0;
        dut.combo_count = 8'd0;
        dut.combo_progress = 4'd0;
        dut.combo_bonus = `CF_BONUS_20;
        catch_drop(`CF_DROP_PLUS5);
        if (score !== 20'd24 || combo_count !== 8'd1)
            $fatal(1, "x4 +20%% combo rounding was incorrect");
        @(negedge clk);
        dut.score = 20'd0;
        dut.combo_count = 8'd0;
        dut.combo_progress = 4'd0;
        dut.combo_bonus = `CF_BONUS_50;
        catch_drop(`CF_DROP_PLUS3);
        if (score !== 20'd18 || combo_count !== 8'd1)
            $fatal(1, "x4 +50%% did not precede combo percentage");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Character QUALITY GUARD owns the collision before roulette Shield;
        // otherwise this same -5 would have been converted into +5 points.
        restart_match();
        @(negedge clk);
        dut.selected_player = 3'd0;
        dut.skill_timer = 10'd10;
        dut.score = 20'd10;
        force dut.u_skill_roulette.active_skill = `CF_SKILL_SHIELD;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        catch_drop(`CF_DROP_MINUS5);
        if (score !== 20'd10 || skill_timer !== 10'd0 || drop_valid[0])
            $fatal(1, "QUALITY GUARD did not take priority over Shield");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Speed Boost changes the normal four-pixel step to six pixels.
        restart_match();
        force dut.u_skill_roulette.active_skill = `CF_SKILL_SPEED_BOOST;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        @(negedge clk);
        btn_right = 1'b1;
        next_frame();
        @(negedge clk);
        btn_right = 1'b0;
        if (player_x !== 9'd154)
            $fatal(1, "Speed Boost did not use the six-pixel movement step");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Guard cancels a bad pickup's score loss; Shield converts it into a
        // positive award.  Both still classify the caught object as combo-bad.
        restart_match();
        @(negedge clk);
        dut.score = 20'd10;
        force dut.u_skill_roulette.active_skill = `CF_SKILL_GUARD;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        catch_drop(`CF_DROP_MINUS5);
        if (score !== 20'd10 || combo_count !== 8'd0)
            $fatal(1, "Guard did not cancel a negative pickup");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        restart_match();
        @(negedge clk);
        dut.score = 20'd10;
        force dut.u_skill_roulette.active_skill = `CF_SKILL_SHIELD;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        catch_drop(`CF_DROP_MINUS5);
        if (score !== 20'd15 || combo_count !== 8'd0)
            $fatal(1, "Shield did not convert a negative pickup to points");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Star Rain replaces the normal random reload with exactly 8 frames
        // (the stored down-counter value is therefore 7).
        restart_match();
        force dut.u_skill_roulette.active_skill = `CF_SKILL_STAR_RAIN;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        next_frame_with_spawn();
        if (dut.spawn_counter !== 6'd7 || drop_valid == 0)
            $fatal(1, "Star Rain did not use its eight-frame spawn period");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Gambler only remaps a raw +1.  Force the spawn LFSR so all three
        // outcomes and the higher-priority special-spawn paths are repeatable.
        restart_match();
        force dut.u_skill_roulette.active_skill = `CF_SKILL_GAMBLER;
        force dut.u_skill_roulette.skill_timer = 8'd10;

        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        force dut.lfsr = 16'h0000;
        next_frame_with_spawn();
        release dut.lfsr;
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_PLUS3)
            $fatal(1, "Gambler outcome 0 did not remap +1 to +3");

        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        force dut.lfsr = 16'h2000;
        next_frame_with_spawn();
        release dut.lfsr;
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_PLUS5)
            $fatal(1, "Gambler outcome 1 did not remap +1 to +5");

        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        force dut.lfsr = 16'h4000;
        next_frame_with_spawn();
        release dut.lfsr;
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_MINUS5)
            $fatal(1, "Gambler outcomes 2/3 did not remap +1 to -5");

        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        dut.effect_kind = `CF_EFFECT_RED_CARD;
        dut.effect_timer = 10'd10;
        force dut.lfsr = 16'h0000;
        next_frame_with_spawn();
        release dut.lfsr;
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_RED_CARD)
            $fatal(1, "Red Card spawn priority lost to Gambler");

        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};
        dut.spawn_counter = 6'd0;
        dut.effect_timer = 10'd0;
        dut.flood_active = 1'b1;
        dut.flood_spawn_phase = 2'd0;
        force dut.lfsr = 16'h0000;
        next_frame_with_spawn();
        release dut.lfsr;
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_SPONGE)
            $fatal(1, "Flood sponge spawn priority lost to Gambler");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Portal wraps in both directions only when the corresponding edge is
        // reached; the normal movement path remains unchanged in between.
        restart_match();
        force dut.u_skill_roulette.active_skill = `CF_SKILL_PORTAL;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        @(negedge clk);
        dut.player_x = `CF_PLAYER_X_MIN;
        btn_left = 1'b1;
        next_frame();
        @(negedge clk);
        btn_left = 1'b0;
        if (player_x !== `CF_PLAYER_X_MAX)
            $fatal(1, "Portal did not wrap left edge to right edge");
        @(negedge clk);
        btn_right = 1'b1;
        next_frame();
        @(negedge clk);
        btn_right = 1'b0;
        if (player_x !== `CF_PLAYER_X_MIN)
            $fatal(1, "Portal did not wrap right edge to left edge");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;

        // Establish the normal two-pixel fall, then replay the same slot with
        // Slow Fall and require exactly one pixel of motion.
        restart_match();
        place_drop(`CF_DROP_PLUS1, 9'd8, 8'd20);
        next_frame();
        if (!drop_valid[0] || dut.drop_y[0] !== 8'd22)
            $fatal(1, "normal fall-speed baseline was not two pixels");
        place_drop(`CF_DROP_PLUS1, 9'd8, 8'd20);
        force dut.u_skill_roulette.active_skill = `CF_SKILL_SLOW_FALL;
        force dut.u_skill_roulette.skill_timer = 8'd10;
        next_frame();
        if (!drop_valid[0] || dut.drop_y[0] !== 8'd21)
            $fatal(1, "Slow Fall did not reduce motion to one pixel");
        release dut.u_skill_roulette.skill_timer;
        release dut.u_skill_roulette.active_skill;
        @(negedge clk);
        dut.drop_valid = {`CF_DROP_SLOTS{1'b0}};

        restart_match();

        // Lightning is instant and sweeps one slot per clock.  Positives are
        // scored and removed in order while a bad object remains untouched.
        @(negedge clk);
        dut.drop_valid = 8'b00000111;
        dut.drop_type[0] = `CF_DROP_PLUS1;
        dut.drop_type[1] = `CF_DROP_MINUS3;
        dut.drop_type[2] = `CF_DROP_PLUS5;
        dut.drop_bounced = {`CF_DROP_SLOTS{1'b0}};
        dut.drop_rising = {`CF_DROP_SLOTS{1'b0}};
        dut.next_pk_score = 20'hFFFFF;
        dut.combo_count = 8'd9;
        dut.combo_progress = 4'd9;
        dut.combo_bonus = `CF_BONUS_NONE;
        dut.lfsr = 16'd0; // milestone deterministically rolls +10%
        // Reproduce natural resolution one clock after a frame left the drop
        // scanner active.  Slot zero would be treated as a final miss unless
        // Lightning exclusively owns its activation clock.
        dut.drop_x[0] = 9'd8;
        dut.drop_y[0] = 8'd228;
        dut.scan_active = 1'b1;
        dut.scan_index = 3'd0;

        dut.u_skill_roulette.active_skill = `CF_SKILL_LIGHTNING;
        dut.u_skill_roulette.skill_start = 1'b1;
        @(posedge clk);
        #1;
        if (dut.effect_sweep_mode !== 2'd3 ||
            dut.effect_sweep_index !== 3'd0 || !drop_valid[0] ||
            combo_count !== 8'd9 || combo_progress !== 4'd9)
            $fatal(1, "Lightning activation raced the active slot-zero scan");

        @(posedge clk); #1;
        if (drop_valid[0] || !drop_valid[1] || score !== 20'd0 ||
            combo_count !== 8'd10 || combo_progress !== 4'd0 ||
            combo_bonus !== `CF_BONUS_10 ||
            dut.effect_sweep_index !== 3'd1 ||
            !dut.score_op_pending)
            $fatal(1, "Lightning slot0 v=%b score=%0d count=%0d prog=%0d bonus=%0d idx=%0d pending=%b",
                   drop_valid[0], score, combo_count, combo_progress,
                   combo_bonus, dut.effect_sweep_index,
                   dut.score_op_pending);

        @(posedge clk); #1;
        if (score !== 20'd1 || dut.score_op_pending ||
            dut.effect_sweep_index !== 3'd1)
            $fatal(1, "Lightning slot zero score operation did not retire");

        @(posedge clk); #1;
        if (!drop_valid[1] || score !== 20'd1 || combo_count !== 8'd10 ||
            dut.effect_sweep_index !== 3'd2)
            $fatal(1, "Lightning did not preserve bad slot one");

        @(posedge clk); #1;
        if (drop_valid[2] || score !== 20'd1 || combo_count !== 8'd11 ||
            dut.effect_sweep_index !== 3'd3 || !dut.score_op_pending)
            $fatal(1, "Lightning slot two did not queue its score operation");

        @(posedge clk); #1;
        if (score !== 20'd7 || dut.score_op_pending ||
            dut.effect_sweep_index !== 3'd3)
            $fatal(1, "Lightning did not apply the new milestone bonus");

        // Slots 3..7 complete, followed by one registered finalize cycle so
        // the last slot uses the same shared score datapath as every other.
        repeat (6) begin
            @(posedge clk);
            #1;
        end
        if (dut.effect_sweep_mode !== 2'd0 ||
            drop_valid !== 8'b00000010 ||
            dut.drop_type[1] !== `CF_DROP_MINUS3 || score !== 20'd7 ||
            combo_count !== 8'd11 || combo_progress !== 4'd1 ||
            combo_bonus !== `CF_BONUS_10)
            $fatal(1, "Lightning final filtering/score/combo was incorrect");

        $display("PASS: all skill hooks, charge roulette, combo, and bonus behavior");
        $finish;
    end
endmodule
