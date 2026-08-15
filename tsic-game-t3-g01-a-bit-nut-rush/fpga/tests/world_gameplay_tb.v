`timescale 1ns/1ps
`include "bit_nut_defs.vh"

// Deterministic course-world regression.
//
// Keep these scenarios separate from state_gameplay_tb: this bench deliberately
// drives the terrain scheduler, road-item bit and signed pit threshold, while
// the legacy state suite keeps terrain dormant.
module world_gameplay_tb;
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
    wire player_falling;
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

    integer i;
    integer hp_after_fall;

    always #1 clk = ~clk;

    bit_nut_state #(
        .GAME_FRAMES(1200),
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
        .player_falling(player_falling),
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

    function integer valid_count;
        input [7:0] value;
        integer bit_index;
        begin
            valid_count = 0;
            for (bit_index = 0; bit_index < 8;
                 bit_index = bit_index + 1)
                valid_count = valid_count + value[bit_index];
        end
    endfunction

    task frame;
        integer pipeline_cycles;
        begin
            @(negedge clk);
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
                        "world pipeline timeout scan=%0d pickup=%0d resolve=%0d spawn=%0d fall=%0d",
                        dut.scan_active, dut.pickup_pending,
                        dut.resolve_pending, dut.spawn_pending,
                        dut.fall_pending);
            end
            @(negedge clk);
        end
    endtask

    task pulse_jump_between_frames;
        begin
            @(negedge clk);
            jump = 1'b1;
            @(negedge clk);
            jump = 1'b0;
            repeat (2) @(negedge clk);
        end
    endtask

    task isolate_runtime;
        begin
            @(negedge clk);
            left = 1'b0;
            right = 1'b0;
            jump = 1'b0;
            bank = 1'b0;
            menu = 1'b0;
            dut.mode = `BN_STATE_PLAY;
            dut.player_x = 9'd52;
            dut.player_y_q4 = 13'sd2944;
            dut.player_vy_q4 = 11'sd0;
            dut.on_surface = 1'b1;
            dut.on_platform = 1'b0;
            dut.jump_stage = 2'd0;
            dut.jump_hold_active = 1'b0;
            dut.jump_pending = 1'b0;
            dut.jump_sampled = 1'b0;
            dut.previous_input = 5'd0;
            dut.hp = 2'd3;
            dut.banked = 20'd0;
            dut.unbanked = 20'd0;
            dut.risk = 7'd0;
            dut.combo = 6'd0;
            dut.shield = 1'b0;
            dut.flight_timer = 9'd0;
            dut.magnet_timer = 9'd0;
            dut.clone_timer = 9'd0;
            dut.ghost_timer = 9'd0;
            dut.double_timer = 9'd0;
            dut.mirror_timer = 9'd0;
            dut.invert_timer = 9'd0;
            dut.inv_timer = 7'd0;
            dut.slot_valid = 8'd0;
            dut.slot_scattered = 8'd0;
            dut.ground_slot_valid = 1'b0;
            dut.ground_slot_index = 3'd0;
            dut.spawn_counter = 7'd127;
            dut.rain_burst_remaining = 2'd0;
            dut.scatter_remaining = 2'd0;
            dut.obstacle_active = 1'b0;
            dut.obstacle_x = 9'd319;
            dut.obstacle_type = 2'd0;
            dut.obstacle_gap = 7'd127;
            dut.terrain_active = 1'b0;
            dut.terrain_x = 10'd0;
            dut.terrain_type = `BN_TERRAIN_GAP_WIDE;
            dut.terrain_gap = 8'hff;
            dut.fall_pending = 1'b0;
            for (i = 0; i < 8; i = i + 1) begin
                dut.slot_x[i] = 9'd0;
                dut.slot_y[i] = 8'd0;
                dut.slot_type[i] = `BN_ITEM_COIN;
            end
        end
    endtask

    task prepare_pit_fall;
        input protected_by_shield;
        input protected_by_inv;
        input protected_by_ghost;
        begin
            isolate_runtime();
            @(negedge clk);
            dut.hp = 2'd2;
            dut.unbanked = 20'd20;
            dut.risk = 7'd50;
            dut.shield = protected_by_shield;
            dut.inv_timer = protected_by_inv ? 7'd10 : 7'd0;
            dut.ghost_timer = protected_by_ghost ? 9'd100 : 9'd0;
            dut.terrain_active = 1'b1;
            dut.terrain_type = `BN_TERRAIN_GAP_WIDE;
            dut.terrain_x = 10'd112; // [48,112), directly under x=52.
            dut.player_y_q4 = 13'sd3550;
            dut.player_vy_q4 = 11'sd30;
            dut.on_surface = 1'b0;
            dut.jump_stage = 2'd1;
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;

        jump = 1'b1;
        frame();
        jump = 1'b0;
        frame();
        if (mode !== `BN_STATE_PLAY)
            $fatal(1, "world test could not start gameplay");

        // Exact geometry contract shared by state collision and renderer.
        if (dut.obstacle_width_for(2'd1) !== 5'd20 ||
            dut.obstacle_height_for(2'd1) !== 6'd12 ||
            dut.obstacle_y_for(2'd1, 1'b0) !== 8'd196)
            $fatal(1, "low obstacle geometry contract changed");
        if (dut.obstacle_width_for(2'd2) !== 5'd14 ||
            dut.obstacle_height_for(2'd2) !== 6'd30 ||
            dut.obstacle_y_for(2'd2, 1'b0) !== 8'd178)
            $fatal(1, "tall obstacle geometry contract changed");
        if (dut.obstacle_width_for(2'd3) !== 5'd28 ||
            dut.obstacle_height_for(2'd3) !== 6'd14 ||
            dut.obstacle_y_for(2'd3, 1'b0) !== 8'd148)
            $fatal(1, "aerial obstacle must remain 28x14 at y=148");
        if (dut.terrain_width_for(`BN_TERRAIN_PLATFORM_LOW) !== 9'd64 ||
            dut.terrain_width_for(`BN_TERRAIN_PLATFORM_HIGH) !== 9'd64 ||
            dut.terrain_width_for(`BN_TERRAIN_GAP_NARROW) !== 9'd48 ||
            dut.terrain_width_for(`BN_TERRAIN_GAP_WIDE) !== 9'd64 ||
            dut.terrain_top_for(`BN_TERRAIN_PLATFORM_LOW) !== 8'd176 ||
            dut.terrain_top_for(`BN_TERRAIN_PLATFORM_HIGH) !== 8'd144)
            $fatal(1, "terrain width/top contract changed");

        // A deterministic two-item rain burst has one empty frame between
        // drops, then reloads the longer breathing interval.
        isolate_runtime();
        @(negedge clk);
        dut.lfsr = 16'hA5C3;
        dut.spawn_counter = 7'd0;
        frame();
        if (valid_count(slot_valid) !== 1 ||
            dut.rain_burst_remaining !== 2'd1 ||
            dut.spawn_counter !== 7'd1 || dut.ground_slot_valid)
            $fatal(1,
                "rain burst first drop invalid count=%0d remain=%0d wait=%0d ground=%0d",
                valid_count(slot_valid), dut.rain_burst_remaining,
                dut.spawn_counter, dut.ground_slot_valid);
        frame();
        if (valid_count(slot_valid) !== 1 || dut.spawn_counter !== 0)
            $fatal(1, "rain burst did not preserve its empty frame");
        frame();
        if (valid_count(slot_valid) !== 2 ||
            dut.rain_burst_remaining !== 0 ||
            dut.spawn_counter < 7'd16 || dut.spawn_counter > 7'd31)
            $fatal(1,
                "rain burst second drop/reload invalid count=%0d remain=%0d wait=%0d",
                valid_count(slot_valid), dut.rain_burst_remaining,
                dut.spawn_counter);

        // Road food scrolls at course speed, remains pinned to y=192 and is
        // collectible through the same eight-slot collision pipeline.
        isolate_runtime();
        @(negedge clk);
        dut.slot_valid[0] = 1'b1;
        dut.ground_slot_valid = 1'b1;
        dut.ground_slot_index = 3'd0;
        dut.slot_x[0] = 9'd150;
        dut.slot_y[0] = 8'd7;
        dut.slot_type[0] = `BN_ITEM_PLUS;
        frame();
        if (!slot_valid[0] || !dut.ground_slot_valid ||
            dut.slot_x[0] !== 9'd148 || dut.slot_y[0] !== 8'd192)
            $fatal(1, "road food motion x=%0d y=%0d ground=%0d",
                   dut.slot_x[0], dut.slot_y[0], dut.ground_slot_valid);
        @(negedge clk);
        dut.player_x = 9'd140;
        frame();
        if (slot_valid[0] || unbanked !== 20'd10)
            $fatal(1, "road food was not collectible valid=%0d score=%0d",
                   slot_valid[0], unbanked);

        // Road food falls into a real gap instead of hovering over it.
        isolate_runtime();
        @(negedge clk);
        dut.terrain_active = 1'b1;
        dut.terrain_type = `BN_TERRAIN_GAP_NARROW;
        dut.terrain_x = 10'd120; // [78,120)
        dut.slot_valid[0] = 1'b1;
        dut.ground_slot_valid = 1'b1;
        dut.ground_slot_index = 3'd0;
        dut.slot_x[0] = 9'd90;
        dut.slot_y[0] = 8'd192;
        dut.slot_type[0] = `BN_ITEM_COIN;
        frame();
        if (!slot_valid[0] || dut.ground_slot_valid ||
            dut.slot_y[0] !== 8'd194)
            $fatal(1, "road food did not fall into gap ground=%0d y=%0d",
                   dut.ground_slot_valid, dut.slot_y[0]);

        // Low and tall ground obstacles both collide with a running player.
        isolate_runtime();
        @(negedge clk);
        dut.obstacle_active = 1'b1;
        dut.obstacle_x = 9'd56;
        dut.obstacle_type = 2'd1;
        frame();
        if (hp !== 2 || obstacle_active)
            $fatal(1, "low obstacle AABB did not damage ground player");

        isolate_runtime();
        @(negedge clk);
        dut.obstacle_active = 1'b1;
        dut.obstacle_x = 9'd56;
        dut.obstacle_type = 2'd2;
        frame();
        if (hp !== 2 || obstacle_active)
            $fatal(1, "tall obstacle AABB did not damage ground player");

        // The aerial hazard is safe while running and dangerous at jump height.
        isolate_runtime();
        @(negedge clk);
        dut.obstacle_active = 1'b1;
        dut.obstacle_x = 9'd56;
        dut.obstacle_type = 2'd3;
        frame();
        if (hp !== 3 || !obstacle_active)
            $fatal(1, "aerial obstacle incorrectly hit ground player");
        @(negedge clk);
        dut.player_y_q4 = 13'sd2400; // y=150, overlaps [148,162).
        dut.player_vy_q4 = 11'sd0;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd1;
        dut.inv_timer = 7'd0;
        frame();
        if (hp !== 2 || obstacle_active)
            $fatal(1, "aerial obstacle did not hit jumping player");

        // Swept landing uses previousFoot<=top and nextFoot>=top. Test both
        // course heights, including the high route that needs two jumps.
        isolate_runtime();
        @(negedge clk);
        dut.terrain_active = 1'b1;
        dut.terrain_type = `BN_TERRAIN_PLATFORM_LOW;
        dut.terrain_x = 10'd120; // [48,120)
        dut.player_y_q4 = 13'sd2416; // top 151, previous foot 175.
        dut.player_vy_q4 = 11'sd20;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd1;
        frame();
        if (!dut.on_surface || !dut.on_platform ||
            player_y !== 8'd152 || jump_stage !== 0)
            $fatal(1,
                "low platform swept landing y=%0d surface=%0d platform=%0d stage=%0d",
                player_y, dut.on_surface, dut.on_platform, jump_stage);

        // Scrolling past the platform edge starts a fall with stage one spent,
        // preserving exactly one airborne rescue press.
        @(negedge clk);
        dut.terrain_x = 10'd40;
        frame();
        if (dut.on_surface || dut.on_platform || jump_stage !== 1)
            $fatal(1,
                "platform edge did not start rescue state surface=%0d platform=%0d stage=%0d",
                dut.on_surface, dut.on_platform, jump_stage);
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 || dut.player_vy_q4 !== -11'sd70)
            $fatal(1, "platform-edge double-jump rescue failed stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);

        isolate_runtime();
        @(negedge clk);
        dut.terrain_active = 1'b1;
        dut.terrain_type = `BN_TERRAIN_PLATFORM_HIGH;
        dut.terrain_x = 10'd104; // [48,104)
        dut.player_y_q4 = 13'sd1904; // top 119, previous foot 143.
        dut.player_vy_q4 = 11'sd20;
        dut.on_surface = 1'b0;
        dut.jump_stage = 2'd2;
        frame();
        if (!dut.on_surface || !dut.on_platform ||
            player_y !== 8'd120 || jump_stage !== 0)
            $fatal(1,
                "high platform swept landing y=%0d surface=%0d platform=%0d stage=%0d",
                player_y, dut.on_surface, dut.on_platform, jump_stage);

        // Entering a narrow gap from the ground also spends stage one and
        // leaves a single second-jump rescue.
        isolate_runtime();
        @(negedge clk);
        dut.terrain_active = 1'b1;
        dut.terrain_type = `BN_TERRAIN_GAP_NARROW;
        dut.terrain_x = 10'd90; // [48,90), under player center x=62.
        frame();
        if (dut.on_surface || jump_stage !== 1)
            $fatal(1, "gap entry did not arm one rescue jump");
        pulse_jump_between_frames();
        frame();
        if (jump_stage !== 2 || dut.player_vy_q4 !== -11'sd70)
            $fatal(1, "gap second-jump rescue failed stage=%0d vy=%0d",
                   jump_stage, dut.player_vy_q4);

        // Signed Q4 threshold resolves before the 8-bit visible y coordinate
        // can wrap. Ghost does not protect pits; damage happens exactly once,
        // then the player is respawned onto a terrain-free runway.
        prepare_pit_fall(1'b0, 1'b0, 1'b1);
        frame();
        if (hp !== 1 || unbanked !== 10 || inv_timer !== 60 ||
            player_x !== 52 || player_y !== 184 || !dut.on_surface ||
            dut.on_platform || jump_stage !== 0 || terrain_active ||
            dut.fall_pending)
            $fatal(1,
                "ghost pit policy/respawn failed hp=%0d unsafe=%0d inv=%0d x=%0d y=%0d terrain=%0d fall=%0d",
                hp, unbanked, inv_timer, player_x, player_y,
                terrain_active, dut.fall_pending);
        hp_after_fall = hp;
        frame();
        if (hp !== hp_after_fall)
            $fatal(1, "pit damage repeated after safe respawn");

        // Shield is consumed by a pit and prevents score/HP loss.
        prepare_pit_fall(1'b1, 1'b0, 1'b0);
        frame();
        if (hp !== 2 || unbanked !== 20 || shield ||
            player_y !== 184 || terrain_active)
            $fatal(1,
                "shield pit protection failed hp=%0d unsafe=%0d shield=%0d",
                hp, unbanked, shield);

        // Existing invulnerability also prevents pit damage without consuming
        // score; its frame timer still advances normally.
        prepare_pit_fall(1'b0, 1'b1, 1'b0);
        frame();
        if (hp !== 2 || unbanked !== 20 || inv_timer !== 9 ||
            player_y !== 184 || terrain_active)
            $fatal(1,
                "invulnerable pit protection failed hp=%0d unsafe=%0d inv=%0d",
                hp, unbanked, inv_timer);

        $display("PASS: T3-A rain, road food, obstacle, platform and gap world");
        $finish;
    end
endmodule
