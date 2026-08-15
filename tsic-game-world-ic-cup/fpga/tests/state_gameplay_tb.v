`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module state_gameplay_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg btn_left = 0;
    reg btn_right = 0;
    reg btn_action = 0;
    reg btn_kick = 0;
    reg btn_menu = 0;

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
    wire [`CF_DROP_SLOTS-1:0] drop_valid;
    wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus;
    wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus;
    wire [`CF_DROP_SLOTS*4-1:0] drop_type_bus;
    wire [`CF_DROP_SLOTS*3-1:0] drop_letter_bus;
    wire [4:0] collect_flash;
    wire [4:0] hit_flash;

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
            frame_tick = 1'b1;
            @(negedge clk);
            frame_tick = 1'b0;
            // Eight slot clocks plus margin for an effect remap sweep.
            repeat (14) @(posedge clk);
        end
    endtask

    task tap_left;
        begin
            @(negedge clk); btn_left = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk); btn_left = 1'b0;
        end
    endtask

    task tap_right;
        begin
            @(negedge clk); btn_right = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk); btn_right = 1'b0;
        end
    endtask

    task tap_action;
        begin
            @(negedge clk); btn_action = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk); btn_action = 1'b0;
        end
    endtask

    task tap_kick;
        begin
            @(negedge clk); btn_kick = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk); btn_kick = 1'b0;
        end
    endtask

    task tap_menu;
        begin
            @(negedge clk); btn_menu = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk); btn_menu = 1'b0;
        end
    endtask

    task place_drop;
        input [3:0] kind;
        input [2:0] letter_index;
        begin
            @(negedge clk);
            dut.drop_valid = 8'h01;
            dut.drop_x[0] = dut.player_x + 9'd4;
            dut.drop_y[0] = `CF_PLAYER_Y - 8'd2;
            dut.drop_type[0] = kind;
            dut.drop_letter[0] = letter_index;
            dut.drop_bounced[0] = 1'b0;
            dut.spawn_counter = 6'd63;
        end
    endtask

    integer letter_index;
    reg [8:0] old_x;
    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk); resetn = 1'b1;
        repeat (2) @(posedge clk);

        if (state !== `CF_STATE_SELECT || selected_player !== 0)
            $fatal(1, "reset did not enter player select");

        tap_right();
        next_frame();
        if (selected_player !== 3'd1)
            $fatal(1, "RIGHT did not select player 2");

        @(negedge clk); dut.selected_player = 3'd0;
        tap_left();
        next_frame();
        if (selected_player !== 3'd4)
            $fatal(1, "LEFT did not wrap across five players");

        tap_action();
        next_frame();
        if (state !== `CF_STATE_PLAY || time_left !== 7'd60 ||
            score !== 0)
            $fatal(1, "ACTION did not start a 60-second match");

        old_x = player_x;
        @(negedge clk); btn_right = 1'b1;
        next_frame();
        @(negedge clk); btn_right = 1'b0;
        if (player_x <= old_x)
            $fatal(1, "held RIGHT did not move the player");

        @(negedge clk);
        dut.second_counter = 6'd59;
        dut.time_left = 7'd60;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (time_left !== 7'd59)
            $fatal(1, "60 Hz second divider did not decrement time");

        // Crossing ten points starts one PK and clears every falling object.
        @(negedge clk);
        dut.score = 20'd8;
        dut.next_pk_score = 20'd10;
        dut.effect_timer = 0;
        place_drop(`CF_DROP_PLUS5, 3'd0);
        next_frame();
        if (score !== 20'd13 || state !== `CF_STATE_QUIZ ||
            drop_valid !== 0 || quiz_correct_side !== 1'b0)
            $fatal(1, "10-point crossing did not enter alternating quiz 0");

        // Time, score, and rain stay frozen throughout quiz/kick/effect UI.
        @(negedge clk);
        dut.time_left = 7'd31;
        dut.second_counter = 6'd59;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = 9'd20;
        dut.drop_y[0] = 8'd50;
        dut.drop_type[0] = `CF_DROP_PLUS1;
        dut.spawn_counter = 0;
        dut.flood_active = 1'b1;
        dut.water_level = 7'd3;
        dut.effect_kind = `CF_EFFECT_VAR_SLOW;
        dut.effect_timer = 10'd11;
        next_frame();
        if (time_left !== 7'd31 || score !== 20'd13 ||
            drop_valid !== 8'h01 || dut.drop_y[0] !== 8'd50 ||
            dut.spawn_counter !== 0 || water_level !== 7'd3 ||
            effect_timer !== 10'd11)
            $fatal(1, "quiz did not freeze time/score/rain/effects");

        @(negedge clk);
        dut.drop_valid = 0;
        dut.flood_active = 0;
        dut.water_level = 0;
        dut.effect_timer = 0;

        tap_action();
        next_frame();
        if (state !== `CF_STATE_QUIZ)
            $fatal(1, "ACTION incorrectly confirmed a PK answer");

        tap_kick();
        next_frame();
        if (state !== `CF_STATE_KICK || kick_timer !== 6'd30)
            $fatal(1, "answer did not start 30-frame kick");

        next_frame();
        if (kick_timer !== 6'd29)
            $fatal(1, "kick animation did not count from 30 to 29");
        repeat (28) next_frame();
        if (state !== `CF_STATE_KICK || kick_timer !== 6'd1)
            $fatal(1, "kick animation ended before 30 frames");
        next_frame();
        if (state !== `CF_STATE_EFFECT ||
            effect_kind !== `CF_EFFECT_THROW_IN ||
            effect_timer !== 10'd480 || !last_answer_correct ||
            time_left !== 7'd31 || score !== 20'd13)
            $fatal(1, "first correct answer did not select throw-in");

        @(negedge clk); dut.effect_prompt_timer = 7'd1;
        next_frame();
        if (state !== `CF_STATE_PLAY)
            $fatal(1, "effect prompt did not return to play");

        // Throw-in lets the player cross the left touchline and reappear on
        // the right for eight seconds.  Rain itself keeps falling normally.
        @(negedge clk);
        dut.player_x = `CF_PLAYER_X_MIN;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = 9'd20;
        dut.drop_y[0] = 8'd20;
        dut.drop_type[0] = `CF_DROP_PLUS1;
        dut.spawn_counter = 6'd63;
        btn_left = 1'b1;
        next_frame();
        @(negedge clk); btn_left = 1'b0;
        if (player_x !== `CF_PLAYER_X_MAX || dut.drop_y[0] !== 8'd22)
            $fatal(1, "throw-in did not wrap player while rain fell");

        // VAR slow motion advances rain only on alternate frames.
        @(negedge clk);
        dut.effect_kind = `CF_EFFECT_VAR_SLOW;
        dut.effect_timer = 10'd20;
        dut.frame_id = 16'd0;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = 9'd20;
        dut.drop_y[0] = 8'd100;
        dut.drop_type[0] = `CF_DROP_PLUS1;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (dut.drop_y[0] !== 8'd100)
            $fatal(1, "slow motion moved on its held phase");
        @(negedge clk); dut.frame_id = 16'd1;
        next_frame();
        if (dut.drop_y[0] !== 8'd102)
            $fatal(1, "slow motion did not move on alternate phase");

        // A one-frame remainder still applies to slot updates before expiry.
        @(negedge clk);
        dut.effect_timer = 10'd1;
        dut.frame_id = 16'd0;
        dut.drop_y[0] = 8'd110;
        next_frame();
        if (effect_timer !== 0 || dut.drop_y[0] !== 8'd110)
            $fatal(1, "last nominal slow-motion frame was dropped");
        next_frame();
        if (dut.drop_y[0] !== 8'd112)
            $fatal(1, "expired slow-motion effect stayed active");

        // Goal-frame protection bounces each bad object exactly once.
        @(negedge clk);
        dut.effect_kind = `CF_EFFECT_GOAL_FRAME;
        dut.effect_timer = 10'd20;
        dut.score = 20'd10;
        place_drop(`CF_DROP_MINUS5, 3'd0);
        next_frame();
        if (!drop_valid[0] || !dut.drop_bounced[0] ||
            dut.drop_y[0] !== 8'd138 || score !== 20'd10)
            $fatal(1, "goal frame did not bounce first bad collision");
        @(negedge clk);
        dut.drop_y[0] = `CF_PLAYER_Y - 8'd2;
        next_frame();
        if (drop_valid[0] || score !== 20'd5)
            $fatal(1, "bounced bad object did not deduct on second hit");

        // Fourth correct result invokes VAR reversal and sweeps bad drops.
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_choice = 1'b0;
        dut.quiz_correct_side = 1'b0;
        dut.good_effect_cursor = 2'd3;
        dut.drop_valid = 8'h03;
        dut.drop_type[0] = `CF_DROP_MINUS3;
        dut.drop_type[1] = `CF_DROP_PLUS3;
        next_frame();
        if (effect_kind !== `CF_EFFECT_VAR_REVERSAL ||
            drop_valid[0] || !drop_valid[1])
            $fatal(1, "VAR reversal did not clear only bad objects");

        // The first wrong result latches an untimed flood.  A later temporary
        // effect must not implicitly turn it off.
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_choice = 1'b1;
        dut.quiz_correct_side = 1'b0;
        dut.bad_effect_toggle = 1'b0;
        dut.effect_kind = `CF_EFFECT_VAR_SLOW;
        dut.effect_timer = 10'd77;
        next_frame();
        if (effect_kind !== `CF_EFFECT_FLOOD || effect_timer !== 0 ||
            !flood_active)
            $fatal(1, "flood was not latched as an untimed hazard");
        @(negedge clk); dut.effect_prompt_timer = 7'd1;
        next_frame();
        if (state !== `CF_STATE_PLAY ||
            effect_kind !== `CF_EFFECT_VAR_SLOW ||
            effect_timer !== 10'd77 || !flood_active)
            $fatal(1, "flood cancelled the prior temporary effect");

        // The second wrong result is red-card mode: existing and new drops
        // become cards, and a collision costs ten points.
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_choice = 1'b1;
        dut.quiz_correct_side = 1'b0;
        dut.bad_effect_toggle = 1'b1;
        dut.drop_valid = 8'h03;
        dut.drop_type[0] = `CF_DROP_PLUS1;
        dut.drop_type[1] = `CF_DROP_TIME;
        next_frame();
        if (effect_kind !== `CF_EFFECT_RED_CARD ||
            effect_timer !== 10'd360 ||
            !flood_active ||
            dut.drop_type[0] !== `CF_DROP_RED_CARD ||
            dut.drop_type[1] !== `CF_DROP_RED_CARD)
            $fatal(1, "red-card sweep did not remap existing drops");

        @(negedge clk); dut.effect_prompt_timer = 7'd1;
        next_frame();
        @(negedge clk);
        dut.drop_valid = 0;
        dut.spawn_counter = 0;
        next_frame();
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_RED_CARD)
            $fatal(1, "red-card mode did not remap a new drop");

        @(negedge clk);
        dut.score = 20'd15;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = dut.player_x + 9'd4;
        dut.drop_y[0] = `CF_PLAYER_Y - 8'd2;
        dut.drop_type[0] = `CF_DROP_PLUS5; // remapped during scan
        dut.spawn_counter = 6'd63;
        next_frame();
        if (score !== 20'd5)
            $fatal(1, "red-card collision did not deduct ten");

        // Flood is persistent (not an eight-second timer), can coexist with
        // later temporary effects, and sponges lower its water by 32.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_kind = `CF_EFFECT_VAR_SLOW;
        dut.effect_timer = 10'd20;
        dut.flood_active = 1'b1;
        dut.water_level = 7'd40;
        dut.frame_id = 16'd0;
        dut.drop_valid = 0;
        dut.flood_spawn_phase = 0;
        dut.spawn_counter = 0;
        next_frame();
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_SPONGE)
            $fatal(1, "persistent flood did not schedule a sponge");
        @(negedge clk);
        dut.drop_x[0] = dut.player_x + 9'd4;
        dut.drop_y[0] = `CF_PLAYER_Y - 8'd2;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (water_level !== 7'd8)
            $fatal(1, "sponge did not lower water by 32");

        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_kind = `CF_EFFECT_FLOOD;
        dut.effect_timer = 10'd0;
        dut.flood_active = 1'b1;
        dut.water_level = `CF_WATER_HIT_LEVEL - 1'b1;
        dut.frame_id = 16'd15;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (state !== `CF_STATE_OVER)
            $fatal(1, "water touching player did not end match");

        // All score/time item arithmetic, including zero/99 saturation.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_timer = 0;
        dut.flood_active = 0;
        dut.water_level = 0;
        dut.score = 0;
        dut.next_pk_score = 20'd100;
        @(negedge clk);
        dut.drop_valid = 8'h80;
        dut.drop_x[7] = dut.player_x + 9'd4;
        dut.drop_y[7] = `CF_PLAYER_Y - 8'd2;
        dut.drop_type[7] = `CF_DROP_PLUS1;
        dut.drop_bounced[7] = 0;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (score !== 20'd1 || drop_valid[7])
            $fatal(1, "+1/slot7 scan failed");
        place_drop(`CF_DROP_PLUS3, 3'd0);
        next_frame();
        if (score !== 20'd4) $fatal(1, "+3 pickup failed");
        place_drop(`CF_DROP_MINUS3, 3'd0);
        next_frame();
        if (score !== 20'd1) $fatal(1, "-3 pickup failed");
        place_drop(`CF_DROP_MINUS5, 3'd0);
        next_frame();
        if (score !== 0) $fatal(1, "negative score did not clamp to zero");
        @(negedge clk); dut.time_left = 7'd20;
        place_drop(`CF_DROP_TIME, 3'd0);
        next_frame();
        if (time_left !== 7'd25) $fatal(1, "TIME did not add five");
        @(negedge clk); dut.time_left = 7'd96;
        place_drop(`CF_DROP_TIME, 3'd0);
        next_frame();
        if (time_left !== 7'd99) $fatal(1, "TIME did not cap at 99");

        // LETTER pickups are accepted in the six-symbol IC-created-future
        // order and latch the easter egg when the sequence is complete.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_timer = 0;
        dut.water_level = 0;
        dut.letter_mask = 0;
        dut.next_letter = 0;
        dut.easter_complete = 0;
        place_drop(`CF_DROP_LETTER, 3'd1);
        next_frame();
        if (letter_mask !== 0 || dut.next_letter !== 0)
            $fatal(1, "out-of-order letter was accepted");
        for (letter_index = 0; letter_index < 6;
             letter_index = letter_index + 1) begin
            place_drop(`CF_DROP_LETTER, letter_index[2:0]);
            next_frame();
        end
        if (letter_mask !== 6'b111111 || !easter_complete)
            $fatal(1, "six-letter easter sequence did not complete");

        // The five questions cycle back to zero.
        @(negedge clk);
        dut.state = `CF_STATE_KICK;
        dut.kick_timer = 6'd1;
        dut.quiz_index = 3'd4;
        dut.quiz_choice = 1'b0;
        dut.quiz_correct_side = 1'b0;
        next_frame();
        if (quiz_index !== 0)
            $fatal(1, "five-question bank did not cycle");

        // The next ten-point boundary advances to 20 and is not retriggered.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_timer = 0;
        dut.flood_active = 0;
        dut.score = 20'd18;
        dut.next_pk_score = 20'd20;
        place_drop(`CF_DROP_PLUS3, 3'd0);
        next_frame();
        if (state !== `CF_STATE_QUIZ || score !== 20'd21 ||
            dut.next_pk_score !== 20'd30)
            $fatal(1, "20-point PK boundary failed");
        @(negedge clk); dut.state = `CF_STATE_PLAY;
        place_drop(`CF_DROP_PLUS1, 3'd0);
        next_frame();
        if (state !== `CF_STATE_PLAY || score !== 20'd22)
            $fatal(1, "old PK boundary retriggered");

        // Player 0 -- QUALITY GUARD lasts up to eight seconds and consumes
        // the next bad collision before goal-frame protection can bounce it.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.selected_player = 3'd0;
        dut.score = 20'd20;
        dut.next_pk_score = 20'd100;
        dut.effect_kind = `CF_EFFECT_GOAL_FRAME;
        dut.effect_timer = 10'd20;
        dut.flood_active = 1'b0;
        dut.water_level = 7'd0;
        dut.skill_cooldown = 10'd0;
        dut.skill_timer = 10'd0;
        dut.skill_flash = 6'd0;
        dut.second_counter = 6'd0;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        tap_action();
        next_frame();
        if (skill_cooldown !== 10'd900 || skill_timer !== 10'd480 ||
            skill_flash !== 6'd60)
            $fatal(1, "QUALITY GUARD did not start with 15s cooldown");
        place_drop(`CF_DROP_MINUS5, 3'd0);
        next_frame();
        if (score !== 20'd20 || drop_valid[0] ||
            dut.drop_bounced[0] || skill_timer !== 0)
            $fatal(1, "QUALITY GUARD did not consume bad drop first");

        // A non-ready skill cannot retrigger.  The active-play frame still
        // advances cooldown/flash by exactly one.
        @(negedge clk);
        dut.selected_player = 3'd1;
        dut.time_left = 7'd10;
        dut.water_level = 7'd10;
        dut.effect_timer = 0;
        dut.second_counter = 0;
        tap_action();
        next_frame();
        if (time_left !== 7'd10 || water_level !== 7'd10 ||
            skill_cooldown !== 10'd898 || skill_flash !== 6'd58)
            $fatal(1, "cooldown allowed an early skill retrigger");

        // Skill duration, cooldown, and activation flash all freeze in PK
        // screens, then resume together in PLAY.
        @(negedge clk);
        dut.state = `CF_STATE_QUIZ;
        dut.skill_cooldown = 10'd123;
        dut.skill_timer = 10'd45;
        dut.skill_flash = 6'd12;
        next_frame();
        if (skill_cooldown !== 10'd123 || skill_timer !== 10'd45 ||
            skill_flash !== 6'd12)
            $fatal(1, "PK did not freeze skill counters");
        @(negedge clk);
        dut.state = `CF_STATE_EFFECT;
        dut.effect_prompt_timer = 7'd10;
        next_frame();
        if (skill_cooldown !== 10'd123 || skill_timer !== 10'd45 ||
            skill_flash !== 6'd12)
            $fatal(1, "effect prompt did not freeze skill counters");
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (skill_cooldown !== 10'd122 || skill_timer !== 10'd44 ||
            skill_flash !== 6'd11)
            $fatal(1, "skill counters did not resume in PLAY");

        // Player 1 -- SUPPLY SUPPORT applies both saturated time and a
        // 32-level flood reduction immediately.
        @(negedge clk);
        dut.selected_player = 3'd1;
        dut.skill_cooldown = 0;
        dut.skill_timer = 0;
        dut.skill_flash = 0;
        dut.time_left = 7'd96;
        dut.water_level = 7'd40;
        dut.second_counter = 0;
        dut.frame_id = 0;
        tap_action();
        next_frame();
        if (time_left !== 7'd99 || water_level !== 7'd8 ||
            skill_cooldown !== 10'd900 || skill_timer !== 0)
            $fatal(1, "SUPPLY SUPPORT arithmetic failed");

        // Player 2 -- YIELD BOOST remaps newly generated normal -3 and -5
        // drops to +1.  Red-card mode retains priority over the skill.
        @(negedge clk);
        dut.selected_player = 3'd2;
        dut.skill_cooldown = 0;
        dut.skill_timer = 0;
        dut.effect_timer = 0;
        dut.flood_active = 0;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        tap_action();
        next_frame();
        if (skill_timer !== 10'd360 || skill_cooldown !== 10'd900)
            $fatal(1, "YIELD BOOST did not start");
        @(negedge clk);
        dut.drop_valid = 0;
        dut.spawn_counter = 0;
        dut.lfsr = 16'h0900; // after shift, 5-bit roll 18 => normal -3
        next_frame();
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_PLUS1)
            $fatal(1, "YIELD BOOST did not remap a new -3 drop");
        @(negedge clk);
        dut.drop_valid = 0;
        dut.spawn_counter = 0;
        dut.lfsr = 16'h0B00; // after shift, 5-bit roll 22 => normal -5
        next_frame();
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_PLUS1)
            $fatal(1, "YIELD BOOST did not remap a new -5 drop");
        @(negedge clk);
        dut.drop_valid = 0;
        dut.spawn_counter = 0;
        dut.lfsr = 16'h0480;
        dut.effect_kind = `CF_EFFECT_RED_CARD;
        dut.effect_timer = 10'd20;
        next_frame();
        if (!drop_valid[0] || dut.drop_type[0] !== `CF_DROP_RED_CARD)
            $fatal(1, "YIELD BOOST incorrectly overrode red-card mode");

        // Player 3 -- INNOVATION BURST doubles all three positive pickups.
        // A doubled +1 crossing ten still advances exactly one PK boundary.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.selected_player = 3'd3;
        dut.skill_cooldown = 0;
        dut.skill_timer = 0;
        dut.effect_timer = 0;
        dut.flood_active = 0;
        dut.score = 0;
        dut.next_pk_score = 20'd100;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        tap_action();
        next_frame();
        if (skill_timer !== 10'd360)
            $fatal(1, "INNOVATION BURST did not start");
        place_drop(`CF_DROP_PLUS1, 3'd0);
        next_frame();
        if (score !== 20'd2) $fatal(1, "burst did not double +1");
        place_drop(`CF_DROP_PLUS3, 3'd0);
        next_frame();
        if (score !== 20'd8) $fatal(1, "burst did not double +3");
        place_drop(`CF_DROP_PLUS5, 3'd0);
        next_frame();
        if (score !== 20'd18) $fatal(1, "burst did not double +5");
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.score = 20'd8;
        dut.next_pk_score = 20'd10;
        place_drop(`CF_DROP_PLUS1, 3'd0);
        next_frame();
        if (state !== `CF_STATE_QUIZ || score !== 20'd10 ||
            dut.next_pk_score !== 20'd20)
            $fatal(1, "burst score did not trigger the correct PK boundary");

        // Player 4 -- SYSTEM INTEGRATION combines its immediate recovery
        // with the existing clear-bad sweep, preserving positive drops.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.selected_player = 3'd4;
        dut.skill_cooldown = 0;
        dut.skill_timer = 0;
        dut.skill_flash = 0;
        dut.time_left = 7'd98;
        dut.water_level = 7'd20;
        dut.second_counter = 0;
        dut.frame_id = 0;
        dut.effect_timer = 0;
        dut.flood_active = 0;
        dut.drop_valid = 8'h03;
        dut.drop_type[0] = `CF_DROP_MINUS3;
        dut.drop_type[1] = `CF_DROP_PLUS3;
        dut.drop_x[0] = 9'd20;
        dut.drop_x[1] = 9'd40;
        dut.drop_y[0] = 8'd20;
        dut.drop_y[1] = 8'd20;
        dut.spawn_counter = 6'd63;
        tap_action();
        next_frame();
        if (time_left !== 7'd99 || water_level !== 7'd4 ||
            drop_valid[0] || !drop_valid[1] ||
            skill_cooldown !== 10'd900)
            $fatal(1, "SYSTEM INTEGRATION recovery/sweep failed");

        // Returning to selection and starting a fresh run clears every
        // skill state without affecting the selected character.
        tap_menu();
        next_frame();
        if (state !== `CF_STATE_SELECT || skill_cooldown !== 0 ||
            skill_timer !== 0 || skill_flash !== 0)
            $fatal(1, "MENU did not clear skill state");
        tap_action();
        next_frame();
        if (state !== `CF_STATE_PLAY || skill_cooldown !== 0 ||
            skill_timer !== 0 || skill_flash !== 0)
            $fatal(1, "new match did not clear skill state");

        // Natural timeout records the score in the persistent top three.
        @(negedge clk);
        dut.state = `CF_STATE_PLAY;
        dut.effect_timer = 0;
        dut.score = 20'd27;
        dut.time_left = 7'd1;
        dut.second_counter = 6'd59;
        dut.drop_valid = 0;
        dut.spawn_counter = 6'd63;
        next_frame();
        if (state !== `CF_STATE_OVER || time_left !== 0 ||
            high_score !== 20'd27)
            $fatal(1, "timeout/top-three commit failed");

        // MENU returns to selection, ACTION starts a fresh score while the
        // three-rank table remains sorted across matches.
        tap_menu();
        next_frame();
        if (state !== `CF_STATE_SELECT || high_score !== 20'd27)
            $fatal(1, "MENU did not return to persistent selection");
        tap_action();
        next_frame();
        @(negedge clk);
        dut.score = 20'd14;
        dut.time_left = 7'd1;
        dut.second_counter = 6'd59;
        next_frame();
        if (high_score !== 20'd27 || rank2_score !== 20'd14)
            $fatal(1, "rank 2 insertion failed");

        tap_menu();
        next_frame();
        tap_action();
        next_frame();
        @(negedge clk);
        dut.score = 20'd20;
        dut.time_left = 7'd1;
        dut.second_counter = 6'd59;
        next_frame();
        if (high_score !== 20'd27 || rank2_score !== 20'd20 ||
            rank3_score !== 20'd14)
            $fatal(1, "top-three sorting failed");

        $display("PASS: World IC Cup state, PK, effects, water, letters");
        $finish;
    end
endmodule
