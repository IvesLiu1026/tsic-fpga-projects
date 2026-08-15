`timescale 1ns/1ps
`include "bit_nut_defs.vh"

module state_gameplay_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg frame_tick = 1'b0;
    reg left = 1'b0;
    reg right = 1'b0;
    reg jump = 1'b0;
    reg bank = 1'b0;
    reg menu = 1'b0;

    wire [1:0] mode;
    wire [8:0] player_x;
    wire [7:0] player_y;
    wire [1:0] jump_stage;
    wire [1:0] hp;
    wire [19:0] banked;
    wire [19:0] unbanked;
    wire [19:0] total_score;
    wire [6:0] risk;
    wire [5:0] combo;
    wire shield;
    wire [8:0] flight_timer;
    wire [8:0] magnet_timer;
    wire [8:0] clone_timer;
    wire [8:0] ghost_timer;
    wire [8:0] double_timer;
    wire [8:0] mirror_timer;
    wire [8:0] invert_timer;
    wire [6:0] inv_timer;
    wire [6:0] seconds_left;
    wire [31:0] frame_counter;
    wire [3:0] last_pickup;
    wire last_pickup_valid;
    wire [4:0] collect_flash;
    wire [4:0] hit_flash;
    wire [4:0] bank_flash;
    wire [7:0] slot_valid;
    wire [71:0] slot_x_packed;
    wire [63:0] slot_y_packed;
    wire [31:0] slot_type_packed;
    wire [7:0] slot_scattered;
    wire obstacle_active;
    wire [8:0] obstacle_x;
    wire [1:0] obstacle_type;
    wire terrain_active;
    wire [9:0] terrain_x;
    wire [1:0] terrain_type;

    integer frozen_time;
    integer frozen_y;
    integer frozen_stage;
    integer start_y;
    integer start_vy;
    integer magnet_x;
    integer magnet_y;

    always #1 clk = ~clk;

    bit_nut_state #(
        .GAME_FRAMES(600),
        .INITIAL_SPAWN(127),
        .OBSTACLE_GAP_BASE(127),
        .TERRAIN_GAP_BASE(255)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(left),
        .btn_right(right),
        .btn_jump(jump),
        .btn_bank(bank),
        .btn_menu(menu),
        .mode(mode),
        .player_x(player_x),
        .player_y(player_y),
        .jump_stage(jump_stage),
        .hp(hp),
        .banked(banked),
        .unbanked(unbanked),
        .total_score(total_score),
        .risk(risk),
        .combo(combo),
        .shield(shield),
        .flight_timer(flight_timer),
        .magnet_timer(magnet_timer),
        .clone_timer(clone_timer),
        .ghost_timer(ghost_timer),
        .double_timer(double_timer),
        .mirror_timer(mirror_timer),
        .invert_timer(invert_timer),
        .inv_timer(inv_timer),
        .seconds_left(seconds_left),
        .frame_counter(frame_counter),
        .last_pickup(last_pickup),
        .last_pickup_valid(last_pickup_valid),
        .collect_flash(collect_flash),
        .hit_flash(hit_flash),
        .bank_flash(bank_flash),
        .slot_valid(slot_valid),
        .slot_x_packed(slot_x_packed),
        .slot_y_packed(slot_y_packed),
        .slot_type_packed(slot_type_packed),
        .slot_scattered(slot_scattered),
        .obstacle_active(obstacle_active),
        .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .terrain_active(terrain_active),
        .terrain_x(terrain_x),
        .terrain_type(terrain_type)
    );

    task frame;
        integer pipeline_cycles;
        begin
            @(negedge clk);
            // This legacy gameplay suite predates course terrain. Keep the
            // world scheduler dormant so its long sequential scenarios remain
            // isolated; world behavior has its own deterministic testbench.
            dut.terrain_active = 1'b0;
            dut.terrain_gap = 8'hff;
            frame_tick = 1'b1;
            @(negedge clk);
            frame_tick = 1'b0;
            pipeline_cycles = 0;
            while (dut.scan_active || dut.pickup_pending ||
                   dut.resolve_pending || dut.spawn_pending ||
                   dut.fall_pending) begin
                @(negedge clk);
                pipeline_cycles = pipeline_cycles + 1;
                if (pipeline_cycles > 128)
                    $fatal(1,
                        "gameplay pipeline timeout scan=%0d pickup=%0d resolve=%0d spawn=%0d fall=%0d",
                        dut.scan_active, dut.pickup_pending,
                        dut.resolve_pending, dut.spawn_pending,
                        dut.fall_pending);
            end
            // Sample all nonblocking assignments on a clean idle edge.
            @(negedge clk);
        end
    endtask

    task place_item;
        input [3:0] kind;
        begin
            @(negedge clk);
            dut.slot_valid[0] = 1'b1;
            dut.slot_scattered[0] = 1'b0;
            dut.ground_slot_valid = 1'b0;
            dut.ground_slot_index = 3'd0;
            dut.slot_x[0] = player_x + 9'd4;
            dut.slot_y[0] = player_y + 8'd4;
            dut.slot_type[0] = kind;
        end
    endtask

    // Generate a BTN3 press that is completely contained between frame ticks.
    // The DUT must retain it in jump_pending until the next frame.
    task pulse_jump_between_frames;
        begin
            @(negedge clk);
            jump = 1'b1;
            @(negedge clk);
            jump = 1'b0;
            repeat (2) @(negedge clk);
        end
    endtask

    task collide_now;
        begin
            @(negedge clk);
            dut.obstacle_active = 1'b1;
            dut.obstacle_x = player_x + 9'd4;
            dut.obstacle_type = 2'd0;
            frame();
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;

        if (mode !== `BN_STATE_TITLE || hp !== 3 || player_y !== 184 ||
            jump_stage !== 0)
            $fatal(1, "reset did not produce clean TITLE state");
        if (dut.next_lfsr(16'hA5C3) !== 16'h4B87)
            $fatal(1, "deterministic LFSR polynomial changed");

        // BTN3 starts from TITLE. Release it before testing the jump edge.
        jump = 1'b1;
        frame();
        if (mode !== `BN_STATE_PLAY)
            $fatal(1, "BTN3 did not start the round");
        jump = 1'b0;
        frame();

        // Normal first jump: the impulse frame includes gravity but not the
        // variable-height boost; a later held frame does include that boost.
        start_y = player_y;
        jump = 1'b1;
        frame();
        if (player_y >= start_y || jump_stage !== 1 ||
            dut.player_vy_q4 !== -11'sd70)
            $fatal(1, "first jump y=%0d stage=%0d vy=%0d",
                   player_y, jump_stage, dut.player_vy_q4);
        frame();
        if (jump_stage !== 1 || dut.player_vy_q4 !== -11'sd66)
            $fatal(1, "held first jump lost variable height: vy=%0d",
                   dut.player_vy_q4);

        // Release and re-press once in the air.  Even though the short pulse
        // ends before frame_tick, it must reset velocity for jump two.
        jump = 1'b0;
        frame();
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 || dut.player_vy_q4 !== -11'sd70)
            $fatal(1, "normal second jump stage=%0d vy=%0d pending=%0d",
                   jump_stage, dut.player_vy_q4, dut.jump_pending);

        // A third airborne pulse is rejected: stage stays two and only normal
        // gravity changes velocity (-70 -> -64).
        start_vy = dut.player_vy_q4;
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 ||
            dut.player_vy_q4 !== start_vy + 11'sd6)
            $fatal(1, "normal third press was not rejected stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);

        repeat (60) frame();
        if (player_y !== 184 || !dut.on_surface || jump_stage !== 0)
            $fatal(1, "double jump did not land y=%0d surface=%0d stage=%0d",
                   player_y, dut.on_surface, jump_stage);

        // A short surface pulse also survives until the next frame.
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 1 || player_y >= 184)
            $fatal(1, "pending short surface press was lost");
        repeat (50) frame();
        if (!dut.on_surface || jump_stage !== 0)
            $fatal(1, "pending short jump did not return to surface");

        // Holding BTN3 while touching down chains a new first jump on the
        // following frame tick.
        jump = 1'b1;
        frame();
        if (jump_stage !== 1)
            $fatal(1, "held chain setup did not start first jump");
        @(negedge clk);
        dut.player_y_q4 = 13'sd2936;
        dut.player_vy_q4 = 11'sd20;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd1;
        dut.jump_hold_active = 1'b1;
        jump = 1'b1;
        frame();
        if (!dut.on_surface || jump_stage !== 0 || player_y !== 184)
            $fatal(1, "held landing did not reset jump budget");
        frame();
        if (dut.on_surface || jump_stage !== 1 || player_y >= 184)
            $fatal(1, "held landing did not chain next jump");
        jump = 1'b0;
        repeat (50) frame();
        if (!dut.on_surface || jump_stage !== 0)
            $fatal(1, "chained jump did not return to surface");

        // Coin goes into UNSAFE score, then the semantic bank event protects it.
        place_item(`BN_ITEM_COIN);
        frame();
        if (unbanked !== 1 || risk !== 2 || combo !== 1)
            $fatal(1, "coin pipeline score=%0d risk=%0d combo=%0d",
                   unbanked, risk, combo);
        bank = 1'b1;
        frame();
        if (banked !== 1 || unbanked !== 0 || risk !== 0)
            $fatal(1, "bank did not protect score");
        bank = 1'b0;
        frame();

        // A shield picked up in this frame owns priority over its obstacle.
        place_item(`BN_ITEM_SHIELD);
        @(negedge clk);
        dut.obstacle_active = 1'b1;
        dut.obstacle_x = player_x + 9'd4;
        dut.obstacle_type = 2'd0;
        frame();
        if (hp !== 3 || shield || obstacle_active)
            $fatal(1, "same-frame shield priority failed");

        // Ghost/obstacle-invalid effect ignores collision without consuming it.
        place_item(`BN_ITEM_GHOST);
        frame();
        if (ghost_timer !== 180)
            $fatal(1, "ghost timer did not load");
        collide_now();
        if (hp !== 3 || !obstacle_active)
            $fatal(1, "ghost did not ignore obstacle");
        @(negedge clk);
        dut.obstacle_active = 1'b0;

        // Heal saturates at three HP.
        @(negedge clk);
        dut.hp = 2;
        place_item(`BN_ITEM_HEAL);
        frame();
        if (hp !== 3)
            $fatal(1, "heal did not restore one HP");
        place_item(`BN_ITEM_HEAL);
        frame();
        if (hp !== 3)
            $fatal(1, "heal overflowed the three-HP maximum");

        // PLUS adds ten; MINUS drains unsafe score before safe score.
        @(negedge clk);
        dut.unbanked = 0;
        dut.banked = 0;
        dut.risk = 0;
        dut.double_timer = 0;
        dut.clone_timer = 0;
        place_item(`BN_ITEM_PLUS);
        frame();
        if (unbanked !== 10)
            $fatal(1, "plus pickup did not add ten: %0d", unbanked);
        @(negedge clk);
        dut.unbanked = 7;
        dut.banked = 3;
        dut.risk = 0;
        place_item(`BN_ITEM_MINUS);
        frame();
        if (unbanked !== 0 || banked !== 0 || risk !== 8)
            $fatal(1, "minus pipeline unsafe=%0d safe=%0d risk=%0d",
                   unbanked, banked, risk);

        // Magnet loaded by slot 0 pulls a nearby slot 1 coin.
        @(negedge clk);
        magnet_x = player_x + 60;
        magnet_y = player_y - 50;
        dut.slot_valid[1] = 1'b1;
        dut.slot_scattered[1] = 1'b0;
        dut.slot_x[1] = magnet_x;
        dut.slot_y[1] = magnet_y;
        dut.slot_type[1] = `BN_ITEM_COIN;
        place_item(`BN_ITEM_MAGNET);
        frame();
        if (magnet_timer !== 240 ||
            dut.slot_x[1] >= magnet_x || dut.slot_y[1] <= magnet_y)
            $fatal(1, "magnet did not pull slot 1: timer=%0d x=%0d y=%0d",
                   magnet_timer, dut.slot_x[1], dut.slot_y[1]);
        @(negedge clk);
        dut.slot_valid[1] = 1'b0;
        dut.magnet_timer = 0;

        // Flight rises with held BTN3, descends on release, and ignores
        // obstacles.  It owns jump stage 3, so presses cannot spend or restore
        // either ordinary jump while flight/post-flight movement is active.
        place_item(`BN_ITEM_FLIGHT);
        frame();
        if (flight_timer !== 300 || player_y !== 80 || jump_stage !== 3)
            $fatal(1, "flight pickup failed timer=%0d y=%0d stage=%0d",
                   flight_timer, player_y, jump_stage);
        jump = 1'b1;
        frame();
        if (player_y >= 80 || jump_stage !== 3)
            $fatal(1, "held BTN3 did not fly upward in locked stage");
        jump = 1'b0;
        start_y = player_y;
        frame();
        if (player_y <= start_y)
            $fatal(1, "released BTN3 did not descend during flight");

        // A pre-existing INVERT item may load its timer, but active flight
        // keeps the player position/surface/stage under flight control.
        start_y = player_y;
        place_item(`BN_ITEM_INVERT);
        frame();
        if (invert_timer !== 180 || flight_timer == 0 ||
            jump_stage !== 3 || dut.on_surface || player_y == 32)
            $fatal(1, "flight did not override invert pickup");

        @(negedge clk);
        dut.unbanked = 3;
        dut.risk = 12;
        bank = 1'b1;
        frame();
        if (banked !== 3 || unbanked !== 0 || risk !== 0)
            $fatal(1, "bank event failed during flight");
        bank = 1'b0;
        collide_now();
        if (hp !== 3)
            $fatal(1, "flight failed to invalidate obstacle");
        @(negedge clk);
        dut.obstacle_active = 1'b0;

        // Expiring flight remains jump-locked in the air.  A fresh pulse does
        // not reset velocity; landing alone restores stage zero.
        dut.flight_timer = 1;
        dut.invert_timer = 0;
        dut.player_y_q4 = 13'sd1280;
        dut.player_vy_q4 = 11'sd0;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd3;
        frame();
        if (flight_timer !== 0 || jump_stage !== 3 || dut.on_surface)
            $fatal(1, "flight expiry lost post-flight lock");
        start_vy = dut.player_vy_q4;
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 3 ||
            dut.player_vy_q4 !== start_vy + 11'sd6)
            $fatal(1, "post-flight press bypassed lock stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);
        @(negedge clk);
        dut.player_y_q4 = 13'sd2936;
        dut.player_vy_q4 = 11'sd20;
        frame();
        if (!dut.on_surface || jump_stage !== 0 || player_y !== 184)
            $fatal(1, "post-flight landing did not reset jump budget");

        // Clone x risk x double is deliberately capped at 8x.
        @(negedge clk);
        dut.flight_timer = 0;
        dut.clone_timer = 100;
        dut.double_timer = 100;
        dut.risk = 64;
        dut.unbanked = 0;
        place_item(`BN_ITEM_COIN);
        frame();
        if (unbanked !== 8)
            $fatal(1, "three multipliers were not capped at 8x: %0d",
                   unbanked);

        // Invert anchors to the ceiling and resets the jump budget.  Its first
        // and second impulses move away from that surface (positive Q4).
        @(negedge clk);
        dut.clone_timer = 0;
        dut.double_timer = 0;
        dut.risk = 0;
        place_item(`BN_ITEM_INVERT);
        frame();
        if (invert_timer !== 180 || player_y !== 32 ||
            jump_stage !== 0 || !dut.on_surface)
            $fatal(1, "invert pickup failed timer=%0d y=%0d stage=%0d",
                   invert_timer, player_y, jump_stage);
        jump = 1'b1;
        frame();
        if (player_y <= 32 || jump_stage !== 1 ||
            dut.player_vy_q4 !== 11'sd70)
            $fatal(1, "inverted first jump stage=%0d y=%0d vy=%0d",
                   jump_stage, player_y, dut.player_vy_q4);
        frame();
        if (dut.player_vy_q4 !== 11'sd66)
            $fatal(1, "inverted held jump lost variable height");
        jump = 1'b0;
        frame();
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 || dut.player_vy_q4 !== 11'sd70)
            $fatal(1, "inverted second jump stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);
        start_vy = dut.player_vy_q4;
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 ||
            dut.player_vy_q4 !== start_vy - 11'sd6)
            $fatal(1, "inverted third press was not rejected stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);

        // Held inverted landing also restores then chains the first jump.
        @(negedge clk);
        dut.player_y_q4 = 13'sd520;
        dut.player_vy_q4 = -11'sd20;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd2;
        dut.jump_hold_active = 1'b1;
        jump = 1'b1;
        frame();
        if (!dut.on_surface || jump_stage !== 0 || player_y !== 32)
            $fatal(1, "inverted held landing did not reset jump budget");
        frame();
        if (dut.on_surface || jump_stage !== 1 || player_y <= 32)
            $fatal(1, "inverted held landing did not chain jump");
        jump = 1'b0;

        // Invert expiry is an explicit orientation reset and wins over the
        // current airborne jump state.
        @(negedge clk);
        dut.invert_timer = 1;
        frame();
        if (invert_timer !== 0 || player_y !== 184 ||
            !dut.on_surface || jump_stage !== 0)
            $fatal(1, "invert expiry did not reset to ground surface");

        // Mirror swaps logical left/right before changing player_x.
        @(negedge clk);
        dut.player_x = 100;
        dut.mirror_timer = 100;
        left = 1'b1;
        frame();
        left = 1'b0;
        if (player_x !== 103)
            $fatal(1, "mirror did not swap left into right: x=%0d",
                   player_x);

        // Damage loses half UNSAFE coins and respawns a limited scattered coin.
        @(negedge clk);
        dut.mirror_timer = 0;
        dut.invert_timer = 0;
        dut.player_y_q4 = 13'sd2944;
        dut.player_vy_q4 = 0;
        dut.on_surface = 1;
        dut.ghost_timer = 0;
        dut.flight_timer = 0;
        dut.inv_timer = 0;
        dut.shield = 0;
        dut.unbanked = 20;
        dut.risk = 50;
        collide_now();
        if (hp !== 2 || unbanked !== 10 || inv_timer !== 60)
            $fatal(1, "damage pipeline hp=%0d unsafe=%0d inv=%0d",
                   hp, unbanked, inv_timer);
        if (slot_scattered == 0)
            $fatal(1, "lost coins were not respawned into limited slots");

        // PAUSE freezes the 60 Hz gameplay timebase.
        menu = 1'b1;
        frame();
        if (mode !== `BN_STATE_PAUSE)
            $fatal(1, "menu event did not pause");
        frozen_time = {seconds_left, dut.second_phase};
        frozen_y = player_y;
        frozen_stage = jump_stage;
        menu = 1'b0;
        repeat (4) frame();
        if ({seconds_left, dut.second_phase} !== frozen_time ||
            inv_timer !== 60 || player_y !== frozen_y ||
            jump_stage !== frozen_stage)
            $fatal(1, "pause advanced gameplay timer/physics/stage");

        // A short BTN3 event resumes from PAUSE but cannot also jump on the
        // resume frame.
        pulse_jump_between_frames();
        frame();
        if (mode !== `BN_STATE_PLAY || player_y !== frozen_y ||
            jump_stage !== frozen_stage)
            $fatal(1, "BTN3 resume also changed physics/stage");

        // OVER restart clears an arbitrary airborne state before gameplay can
        // begin again.
        @(negedge clk);
        dut.mode = `BN_STATE_OVER;
        dut.player_y_q4 = 13'sd1600;
        dut.player_vy_q4 = -11'sd40;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd2;
        dut.jump_hold_active = 1'b1;
        pulse_jump_between_frames();
        frame();
        if (mode !== `BN_STATE_PLAY || player_y !== 184 ||
            !dut.on_surface || jump_stage !== 0)
            $fatal(1, "OVER restart did not clear jump state");

        // The active-low board reset has the same explicit jump-state priority.
        @(negedge clk);
        resetn = 1'b0;
        repeat (2) @(negedge clk);
        if (mode !== `BN_STATE_TITLE || player_y !== 184 ||
            !dut.on_surface || jump_stage !== 0)
            $fatal(1, "reset did not clear jump state");

        $display("PASS: T3-A state, double jump, flight lock and pause");
        $finish;
    end
endmodule
