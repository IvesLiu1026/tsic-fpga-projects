`timescale 1ns/1ps
`include "bit_nut_defs.vh"

// BIT NUT RUSH gameplay state.
//
// frame_tick is the only gameplay timebase.  Between two 60 Hz ticks, one
// shared datapath scans the eight item slots over sixteen pixel-clock cycles
// (one move cycle plus one collision cycle per slot), resolves the obstacle,
// and finally performs one spawn operation.  This is a deliberate hardware
// design: the collision/score logic is reused rather than copied eight times,
// while the register boundary keeps the path short enough for video timing.
module bit_nut_state #(
    parameter integer GAME_FRAMES = 5400,
    parameter integer INITIAL_SPAWN = 6,
    parameter integer OBSTACLE_GAP_BASE = 60,
    parameter integer TERRAIN_GAP_BASE = 90
) (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        btn_jump,
    input  wire        btn_bank,
    input  wire        btn_menu,

    output reg  [1:0]  mode,
    output reg  [8:0]  player_x,
    output wire [7:0]  player_y,
    // 0=surface, 1=first jump, 2=second jump, 3=flight/post-flight lock.
    output reg  [1:0]  jump_stage,
    output wire        player_falling,
    output reg  [1:0]  hp,
    output reg  [19:0] banked,
    output reg  [19:0] unbanked,
    output wire [19:0] total_score,
    output reg  [6:0]  risk,
    output reg  [5:0]  combo,
    output reg         shield,
    output reg  [8:0]  flight_timer,
    output reg  [8:0]  magnet_timer,
    output reg  [8:0]  clone_timer,
    output reg  [8:0]  ghost_timer,
    output reg  [8:0]  double_timer,
    output reg  [8:0]  mirror_timer,
    output reg  [8:0]  invert_timer,
    output reg  [6:0]  inv_timer,
    output reg  [6:0]  seconds_left,
    output reg  [31:0] frame_counter,
    output reg  [3:0]  last_pickup,
    output reg         last_pickup_valid,
    output reg  [4:0]  collect_flash,
    output reg  [4:0]  hit_flash,
    output reg  [4:0]  bank_flash,

    output reg  [7:0]  slot_valid,
    output wire [71:0] slot_x_packed,
    output wire [63:0] slot_y_packed,
    output wire [31:0] slot_type_packed,
    output reg  [7:0]  slot_scattered,

    output reg         obstacle_active,
    output reg  [8:0]  obstacle_x,
    output reg  [1:0]  obstacle_type,

    output reg         terrain_active,
    // Right edge; 10 bits let a wide feature enter smoothly from x=319.
    output reg  [9:0]  terrain_x,
    output reg  [1:0]  terrain_type,
    // Shared clipped left edge.  Computing this once in the state block keeps
    // the renderer from synthesizing a second variable-width subtractor.
    output wire [9:0]  terrain_left
);
    localparam integer INITIAL_SECONDS = (GAME_FRAMES + 59) / 60;
    localparam signed [12:0] GROUND_Q4 = 13'sd2944;
    localparam signed [12:0] CEILING_Q4 = 13'sd512;
    localparam signed [10:0] JUMP_V_Q4 = -11'sd76;
    localparam signed [10:0] GRAVITY_Q4 = 11'sd6;

    reg signed [12:0] player_y_q4;
    reg signed [10:0] player_vy_q4;
    reg on_surface;
    reg [5:0] second_phase;
    reg [15:0] lfsr;
    reg [6:0] spawn_counter;
    reg [1:0] rain_burst_remaining;
    reg [6:0] obstacle_gap;
    reg [7:0] terrain_gap;
    reg [1:0] scatter_remaining;
    reg fall_pending;
    reg on_platform;

    reg [8:0] slot_x [0:7];
    reg [7:0] slot_y [0:7];
    reg [3:0] slot_type [0:7];
    // At most one road item exists, so store its three-bit slot owner instead
    // of eight one-hot flags.  It still reuses the same slot, ROM and collision
    // pipeline as rain, while saving flags plus an eight-input reduction tree.
    reg       ground_slot_valid;
    reg [2:0] ground_slot_index;
    wire has_grounded = ground_slot_valid;

    reg [4:0] previous_input;
    wire bank_edge = btn_bank && !previous_input[3];
    wire menu_edge = btn_menu && !previous_input[4];
    wire high_risk = risk[6] && risk[5];
    wire [1:0] world_speed = high_risk ? 2'd3 : 2'd2;

    // BTN3 can be pressed and released many pixel clocks before the next
    // 60 Hz frame_tick.  Keep that event until the gameplay FSM consumes the
    // frame.  This always block is the sole owner of both capture registers;
    // the state machine only reads jump_press_event.
    reg jump_pending;
    reg jump_sampled;
    // Gameplay consumes only the sticky register.  When a debounced edge
    // lands on the exact frame_tick clock, the capture block below keeps it
    // for the following frame instead of feeding the wide gameplay priority
    // tree combinationally from jump_sampled.
    wire jump_press_event = jump_pending;
    always @(posedge clk) begin
        if (!resetn) begin
            jump_pending <= 1'b0;
            jump_sampled <= 1'b0;
        end else begin
            jump_sampled <= btn_jump;
            if (btn_jump && !jump_sampled)
                jump_pending <= 1'b1;
            else if (frame_tick)
                jump_pending <= 1'b0;
        end
    end

    // A rejected third press must not accidentally re-enable variable-height
    // thrust.  Only a successfully started first/second jump owns this latch.
    reg jump_hold_active;

    reg scan_active;
    reg [2:0] scan_index;
    reg scan_collision_phase;
    wire scan_slot_grounded =
        ground_slot_valid && scan_index == ground_slot_index;
    reg resolve_pending;
    reg spawn_pending;
    reg pickup_pending;
    reg [3:0] pickup_type_pending;

    reg free_found;
    reg [2:0] free_index;
    integer free_i;
    always @* begin
        free_found = 1'b0;
        free_index = 3'd0;
        for (free_i = 0; free_i < 8; free_i = free_i + 1) begin
            if (!free_found && !slot_valid[free_i]) begin
                free_found = 1'b1;
                free_index = free_i[2:0];
            end
        end
    end

    genvar packed_i;
    generate
        for (packed_i = 0; packed_i < 8; packed_i = packed_i + 1) begin : g_pack
            assign slot_x_packed[packed_i*9 +: 9] = slot_x[packed_i];
            assign slot_y_packed[packed_i*8 +: 8] = slot_y[packed_i];
            assign slot_type_packed[packed_i*4 +: 4] = slot_type[packed_i];
        end
    endgenerate

    wire [20:0] total_wide = {1'b0, banked} + {1'b0, unbanked};
    assign total_score =
        (total_wide > 21'd999999) ? 20'd999999 : total_wide[19:0];
    assign player_y = player_y_q4[11:4];
    // "Falling" means moving back toward the active surface.  Inverted
    // gravity therefore reverses the velocity-sign interpretation.
    assign player_falling = !on_surface &&
        ((invert_timer != 0) ? player_vy_q4[10] : !player_vy_q4[10]);

    function [15:0] next_lfsr;
        input [15:0] value;
        reg feedback;
        begin
            feedback = value[15] ^ value[13] ^ value[12] ^ value[10];
            next_lfsr = {value[14:0], feedback};
        end
    endfunction

    function [6:0] risk_plus;
        input [6:0] value;
        input [6:0] delta;
        reg [7:0] sum;
        begin
            sum = {1'b0, value} + {1'b0, delta};
            risk_plus = (sum > 8'd127) ? 7'd127 : sum[6:0];
        end
    endfunction

    function [19:0] score_plus;
        input [19:0] value;
        input [7:0] delta;
        reg [20:0] sum;
        begin
            sum = {1'b0, value} + delta;
            score_plus = (sum > 21'd999999) ? 20'd999999 : sum[19:0];
        end
    endfunction

    function [3:0] spawn_type_for;
        input [4:0] roll;
        begin
            if (roll < 5'd14)
                spawn_type_for = `BN_ITEM_COIN;
            else if (roll < 5'd18)
                spawn_type_for = `BN_ITEM_GOLD;
            else begin
                case (roll)
                    5'd18: spawn_type_for = `BN_ITEM_SHIELD;
                    5'd19: spawn_type_for = `BN_ITEM_FLIGHT;
                    5'd20: spawn_type_for = `BN_ITEM_MAGNET;
                    5'd21: spawn_type_for = `BN_ITEM_HEAL;
                    5'd22: spawn_type_for = `BN_ITEM_CLONE;
                    5'd23: spawn_type_for = `BN_ITEM_GHOST;
                    5'd24: spawn_type_for = `BN_ITEM_DOUBLE;
                    5'd25: spawn_type_for = `BN_ITEM_PLUS;
                    5'd26: spawn_type_for = `BN_ITEM_MINUS;
                    5'd27: spawn_type_for = `BN_ITEM_MIRROR;
                    5'd28: spawn_type_for = `BN_ITEM_INVERT;
                    5'd29: spawn_type_for = `BN_ITEM_GOLD;
                    default: spawn_type_for = `BN_ITEM_COIN;
                endcase
            end
        end
    endfunction

    function [4:0] obstacle_width_for;
        input [1:0] kind;
        begin
            case (kind)
                2'd0: obstacle_width_for = 5'd18;
                2'd1: obstacle_width_for = 5'd20;
                2'd2: obstacle_width_for = 5'd14;
                default: obstacle_width_for = 5'd28;
            endcase
        end
    endfunction

    function [5:0] obstacle_height_for;
        input [1:0] kind;
        begin
            case (kind)
                2'd0: obstacle_height_for = 6'd18;
                2'd1: obstacle_height_for = 6'd12;
                2'd2: obstacle_height_for = 6'd30;
                default: obstacle_height_for = 6'd14;
            endcase
        end
    endfunction

    function [7:0] obstacle_y_for;
        input [1:0] kind;
        input inverted;
        reg [5:0] height;
        begin
            height = obstacle_height_for(kind);
            if (inverted)
                obstacle_y_for = `BN_CEILING_Y + `BN_PLAYER_H - 8'd2;
            else if (kind == 2'd3)
                // Aerial hazard: safe while running low, dangerous when the
                // player jumps into it.  Other kinds remain ground obstacles.
                obstacle_y_for = 8'd148;
            else
                obstacle_y_for =
                    `BN_GROUND_Y + `BN_PLAYER_H - height;
        end
    endfunction

    function [8:0] terrain_width_for;
        input [1:0] kind;
        begin
            // Hardware-friendly geometry: all ordinary features are 64 px;
            // the narrow gap only clears bit 4 (64-16=48).  That keeps the
            // distinct short/long gap routes without a four-way wide mux.
            terrain_width_for =
                (kind == `BN_TERRAIN_GAP_NARROW) ? 9'd48 : 9'd64;
        end
    endfunction

    function [7:0] terrain_top_for;
        input [1:0] kind;
        begin
            terrain_top_for =
                (kind == `BN_TERRAIN_PLATFORM_HIGH) ? 8'd144 : 8'd176;
        end
    endfunction

    wire [8:0] terrain_width_live = terrain_width_for(terrain_type);
    assign terrain_left =
        (terrain_x > {1'b0, terrain_width_live}) ?
        terrain_x - {1'b0, terrain_width_live} : 10'd0;
    wire signed [12:0] platform_player_q4 =
        (terrain_type == `BN_TERRAIN_PLATFORM_HIGH) ?
        13'sd1920 : 13'sd2432;

    function [3:0] active_multiplier;
        input coin_like;
        reg [4:0] value;
        begin
            value = 5'd1;
            if (double_timer != 0)
                value = value << 1;
            if (risk[6])
                value = value << 1;
            if (coin_like && clone_timer != 0)
                value = value << 1;
            active_multiplier = (value > 5'd8) ? 4'd8 : value[3:0];
        end
    endfunction

    function item_is_magnetic;
        input [3:0] kind;
        begin
            item_is_magnetic = (kind <= `BN_ITEM_PLUS);
        end
    endfunction

    reg signed [13:0] y_work;
    reg signed [11:0] vy_work;
    reg [8:0] player_x_work;
    reg move_left_work;
    reg move_right_work;
    reg [8:0] item_x_work;
    reg [7:0] item_y_work;
    reg [8:0] target_x_work;
    reg [7:0] target_y_work;
    reg [3:0] multiplier_work;
    reg [7:0] delta_work;
    reg [19:0] lost_work;
    reg [19:0] remaining_work;
    reg [15:0] random_x_work;
    reg [15:0] random_type_work;
    reg signed [9:0] obstacle_dx_work;
    reg signed [8:0] obstacle_dy_work;
    reg signed [9:0] obstacle_dx_max_work;
    reg signed [8:0] obstacle_dy_max_work;
    reg [7:0] obstacle_y_work;
    reg gap_under_player_work;
    reg platform_overlap_work;
    reg jump_started_work;
    reg obstacle_hit_work;
    reg hazard_ignored_work;
    integer reset_i;

    always @(posedge clk) begin
        if (!resetn) begin
            mode <= `BN_STATE_TITLE;
            player_x <= 9'd52;
            player_y_q4 <= GROUND_Q4;
            player_vy_q4 <= 11'sd0;
            on_surface <= 1'b1;
            jump_stage <= 2'd0;
            jump_hold_active <= 1'b0;
            hp <= 2'd3;
            banked <= 20'd0;
            unbanked <= 20'd0;
            risk <= 7'd0;
            combo <= 6'd0;
            shield <= 1'b0;
            flight_timer <= 9'd0;
            magnet_timer <= 9'd0;
            clone_timer <= 9'd0;
            ghost_timer <= 9'd0;
            double_timer <= 9'd0;
            mirror_timer <= 9'd0;
            invert_timer <= 9'd0;
            inv_timer <= 7'd0;
            seconds_left <= INITIAL_SECONDS[6:0];
            second_phase <= 6'd59;
            frame_counter <= 32'd0;
            lfsr <= 16'hA5C3;
            spawn_counter <= INITIAL_SPAWN[6:0];
            rain_burst_remaining <= 2'd0;
            obstacle_gap <= OBSTACLE_GAP_BASE[6:0];
            terrain_gap <= TERRAIN_GAP_BASE[7:0];
            scatter_remaining <= 2'd0;
            fall_pending <= 1'b0;
            on_platform <= 1'b0;
            last_pickup <= 4'd0;
            last_pickup_valid <= 1'b0;
            collect_flash <= 5'd0;
            hit_flash <= 5'd0;
            bank_flash <= 5'd0;
            obstacle_active <= 1'b0;
            obstacle_x <= 9'd319;
            obstacle_type <= 2'd0;
            terrain_active <= 1'b0;
            terrain_x <= 10'd0;
            // First spawned feature becomes PLATFORM_LOW.
            terrain_type <= `BN_TERRAIN_GAP_WIDE;
            slot_valid <= 8'd0;
            slot_scattered <= 8'd0;
            ground_slot_valid <= 1'b0;
            ground_slot_index <= 3'd0;
            previous_input <= 5'd0;
            scan_active <= 1'b0;
            scan_index <= 3'd0;
            scan_collision_phase <= 1'b0;
            resolve_pending <= 1'b0;
            spawn_pending <= 1'b0;
            pickup_pending <= 1'b0;
            pickup_type_pending <= `BN_ITEM_COIN;
            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1) begin
                slot_x[reset_i] <= 9'd0;
                slot_y[reset_i] <= 8'd0;
                slot_type[reset_i] <= `BN_ITEM_COIN;
            end
        end else if (frame_tick) begin
            // Inputs are sampled only at 60 Hz.  TITLE, PAUSE and OVER leave
            // every gameplay timer frozen.
            previous_input <= {
                btn_menu, btn_bank, btn_jump, btn_right, btn_left
            };
            scan_active <= 1'b0;
            scan_collision_phase <= 1'b0;
            resolve_pending <= 1'b0;
            spawn_pending <= 1'b0;
            pickup_pending <= 1'b0;

            if (mode == `BN_STATE_TITLE || mode == `BN_STATE_OVER) begin
                frame_counter <= frame_counter + 1'b1;
                lfsr <= next_lfsr(lfsr);
                if (jump_press_event || menu_edge) begin
                    mode <= `BN_STATE_PLAY;
                    player_x <= 9'd52;
                    player_y_q4 <= GROUND_Q4;
                    player_vy_q4 <= 11'sd0;
                    on_surface <= 1'b1;
                    // Restart always wins over stale airborne/flight state.
                    jump_stage <= 2'd0;
                    jump_hold_active <= 1'b0;
                    hp <= 2'd3;
                    banked <= 20'd0;
                    unbanked <= 20'd0;
                    risk <= 7'd0;
                    combo <= 6'd0;
                    shield <= 1'b0;
                    flight_timer <= 9'd0;
                    magnet_timer <= 9'd0;
                    clone_timer <= 9'd0;
                    ghost_timer <= 9'd0;
                    double_timer <= 9'd0;
                    mirror_timer <= 9'd0;
                    invert_timer <= 9'd0;
                    inv_timer <= 7'd0;
                    seconds_left <= INITIAL_SECONDS[6:0];
                    second_phase <= 6'd59;
                    spawn_counter <= INITIAL_SPAWN[6:0];
                    rain_burst_remaining <= 2'd0;
                    obstacle_gap <= OBSTACLE_GAP_BASE[6:0];
                    terrain_gap <= TERRAIN_GAP_BASE[7:0];
                    scatter_remaining <= 2'd0;
                    fall_pending <= 1'b0;
                    on_platform <= 1'b0;
                    last_pickup_valid <= 1'b0;
                    collect_flash <= 5'd0;
                    hit_flash <= 5'd0;
                    bank_flash <= 5'd0;
                    obstacle_active <= 1'b0;
                    obstacle_x <= 9'd319;
                    obstacle_type <= 2'd0;
                    terrain_active <= 1'b0;
                    terrain_x <= 10'd0;
                    terrain_type <= `BN_TERRAIN_GAP_WIDE;
                    slot_valid <= 8'd0;
                    slot_scattered <= 8'd0;
                    ground_slot_valid <= 1'b0;
                    ground_slot_index <= 3'd0;
                    lfsr <= next_lfsr(lfsr ^ 16'h6D2B);
                    for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1) begin
                        slot_x[reset_i] <= 9'd0;
                        slot_y[reset_i] <= 8'd0;
                        slot_type[reset_i] <= `BN_ITEM_COIN;
                    end
                end
            end else if (mode == `BN_STATE_PAUSE) begin
                // This branch only resumes.  Physics and jump_stage stay
                // frozen, so the same BTN3 event cannot also start a jump.
                if (jump_press_event || menu_edge)
                    mode <= `BN_STATE_PLAY;
            end else if (menu_edge) begin
                mode <= `BN_STATE_PAUSE;
            end else if (seconds_left == 7'd1 && second_phase == 6'd0) begin
                mode <= `BN_STATE_OVER;
                seconds_left <= 7'd0;
                unbanked <= 20'd0;
                risk <= 7'd0;
                flight_timer <= 9'd0;
                magnet_timer <= 9'd0;
                clone_timer <= 9'd0;
                ghost_timer <= 9'd0;
                double_timer <= 9'd0;
                mirror_timer <= 9'd0;
                invert_timer <= 9'd0;
                jump_stage <= 2'd0;
                jump_hold_active <= 1'b0;
                on_platform <= 1'b0;
                fall_pending <= 1'b0;
            end else begin
                frame_counter <= frame_counter + 1'b1;
                if (second_phase == 0) begin
                    second_phase <= 6'd59;
                    if (seconds_left != 0)
                        seconds_left <= seconds_left - 1'b1;
                end else begin
                    second_phase <= second_phase - 1'b1;
                end

                if (flight_timer != 0) flight_timer <= flight_timer - 1'b1;
                if (magnet_timer != 0) magnet_timer <= magnet_timer - 1'b1;
                if (clone_timer != 0) clone_timer <= clone_timer - 1'b1;
                if (ghost_timer != 0) ghost_timer <= ghost_timer - 1'b1;
                if (double_timer != 0) double_timer <= double_timer - 1'b1;
                if (mirror_timer != 0) mirror_timer <= mirror_timer - 1'b1;
                if (invert_timer != 0) invert_timer <= invert_timer - 1'b1;
                if (inv_timer != 0) inv_timer <= inv_timer - 1'b1;
                if (collect_flash != 0) collect_flash <= collect_flash - 1'b1;
                if (hit_flash != 0) hit_flash <= hit_flash - 1'b1;
                if (bank_flash != 0) bank_flash <= bank_flash - 1'b1;

                if (bank_edge && unbanked != 0) begin
                    // total_score already owns the shared 21-bit add and
                    // 999999 saturation logic.  Reuse it here instead of
                    // synthesizing the same wide bank operation a second time.
                    banked <= total_score;
                    unbanked <= 20'd0;
                    risk <= 7'd0;
                    combo <= 6'd0;
                    bank_flash <= 5'd18;
                end

                move_left_work =
                    (mirror_timer > 9'd1) ? btn_right : btn_left;
                move_right_work =
                    (mirror_timer > 9'd1) ? btn_left : btn_right;
                player_x_work = player_x;
                if (move_left_work && !move_right_work) begin
                    if (player_x > 9'd18)
                        player_x_work = player_x - 9'd3;
                    else
                        player_x_work = 9'd16;
                end else if (move_right_work && !move_left_work) begin
                    if (player_x < 9'd181)
                        player_x_work = player_x + 9'd3;
                    else
                        player_x_work = 9'd184;
                end
                player_x <= player_x_work;

                // Physics uses the post-input x coordinate.  This keeps the
                // three-pixel edge cases identical to the browser mirror:
                // stepping into a pit or off a platform takes effect now,
                // rather than one 60 Hz frame later.
                gap_under_player_work =
                    terrain_active && terrain_type[1] &&
                    ({1'b0, player_x_work} + 10'd10 >=
                        terrain_left) &&
                    ({1'b0, player_x_work} + 10'd10 < terrain_x);
                platform_overlap_work =
                    terrain_active && !terrain_type[1] &&
                    ({1'b0, player_x_work} +
                        {1'b0, `BN_PLAYER_W} > terrain_left) &&
                    ({1'b0, player_x_work} < terrain_x);

                if (flight_timer > 9'd1) begin
                    // Three-button profile: hold BTN3 to rise and release it
                    // to descend naturally.  The semantic bank pulse remains
                    // independent and cannot steer flight.
                    if (btn_jump) begin
                        if (player_y_q4 > 13'sd672)
                            player_y_q4 <= player_y_q4 - 13'sd32;
                        else
                            player_y_q4 <= 13'sd640;
                    end else begin
                        if (player_y_q4 < 13'sd2432)
                            player_y_q4 <= player_y_q4 + 13'sd32;
                        else
                            player_y_q4 <= 13'sd2464;
                    end
                    player_vy_q4 <= 11'sd0;
                    on_surface <= 1'b0;
                    on_platform <= 1'b0;
                    jump_stage <= 2'd3;
                    jump_hold_active <= 1'b0;
                end else if (invert_timer == 9'd1) begin
                    // Invert expiry has priority over ordinary gravity.  A
                    // still-active flight took the branch above instead.
                    player_y_q4 <= GROUND_Q4;
                    player_vy_q4 <= 11'sd0;
                    on_surface <= 1'b1;
                    on_platform <= 1'b0;
                    jump_stage <= 2'd0;
                    jump_hold_active <= 1'b0;
                end else begin
                    y_work = player_y_q4;
                    vy_work = player_vy_q4;
                    jump_started_work = 1'b0;

                    // A platform is a real surface, but it scrolls beneath the
                    // player.  Walking past either edge starts a fall.
                    if (on_platform && !platform_overlap_work) begin
                        on_surface <= 1'b0;
                        on_platform <= 1'b0;
                        // The old on_surface value stays visible for this frame
                        // as a tiny coyote window.  If the player does not jump
                        // now, stage 1 preserves one airborne rescue jump.
                        if (jump_stage == 2'd0)
                            jump_stage <= 2'd1;
                    end

                    // Holding BTN3 across a landing chains another first jump.
                    // A captured short press works too, even when BTN3 is
                    // already released by this frame.
                    if (on_surface &&
                        (btn_jump || jump_press_event)) begin
                        vy_work = (invert_timer > 9'd1) ?
                                  -JUMP_V_Q4 : JUMP_V_Q4;
                        on_surface <= 1'b0;
                        on_platform <= 1'b0;
                        jump_stage <= 2'd1;
                        jump_hold_active <= 1'b1;
                        jump_started_work = 1'b1;
                    end else if (!on_surface &&
                                 jump_press_event &&
                                 jump_stage == 2'd1) begin
                        // One release-and-repress resets velocity away from the
                        // active surface.  Stages 2 and 3 reject further
                        // airborne presses.
                        vy_work = (invert_timer > 9'd1) ?
                                  -JUMP_V_Q4 : JUMP_V_Q4;
                        jump_stage <= 2'd2;
                        on_platform <= 1'b0;
                        jump_hold_active <= 1'b1;
                        jump_started_work = 1'b1;
                    end
                    if (!btn_jump)
                        jump_hold_active <= 1'b0;
                    if (!on_surface &&
                        btn_jump && jump_hold_active &&
                        !jump_started_work) begin
                        if (invert_timer <= 9'd1 && vy_work < 0)
                            vy_work = vy_work - 12'sd2;
                        else if (invert_timer > 9'd1 && vy_work > 0)
                            vy_work = vy_work + 12'sd2;
                    end
                    if (invert_timer > 9'd1)
                        vy_work = vy_work - GRAVITY_Q4;
                    else
                        vy_work = vy_work + GRAVITY_Q4;
                    y_work = y_work + vy_work;

                    if (invert_timer <= 9'd1 &&
                        platform_overlap_work &&
                        !vy_work[11] &&
                        player_y_q4 <= platform_player_q4 &&
                        y_work >= platform_player_q4) begin
                        player_y_q4 <= platform_player_q4;
                        player_vy_q4 <= 11'sd0;
                        on_surface <= 1'b1;
                        on_platform <= 1'b1;
                        jump_stage <= 2'd0;
                    end else if (invert_timer <= 9'd1 &&
                                 y_work >= 14'sd3584) begin
                        // Keep the signed Q4 position until the shared hazard
                        // resolver applies damage and respawns.  Testing here
                        // avoids an 8-bit player_y wrap below the pit.
                        player_y_q4 <= y_work[12:0];
                        player_vy_q4 <= vy_work[10:0];
                        on_surface <= 1'b0;
                        on_platform <= 1'b0;
                        fall_pending <= 1'b1;
                    end else if (invert_timer <= 9'd1 &&
                                 y_work >= GROUND_Q4 &&
                                 !gap_under_player_work) begin
                        player_y_q4 <= GROUND_Q4;
                        player_vy_q4 <= 11'sd0;
                        on_surface <= 1'b1;
                        on_platform <= 1'b0;
                        jump_stage <= 2'd0;
                    end else if (invert_timer > 9'd1 &&
                                 y_work <= CEILING_Q4) begin
                        player_y_q4 <= CEILING_Q4;
                        player_vy_q4 <= 11'sd0;
                        on_surface <= 1'b1;
                        on_platform <= 1'b0;
                        jump_stage <= 2'd0;
                    end else begin
                        player_y_q4 <= y_work[12:0];
                        player_vy_q4 <= vy_work[10:0];
                        if (invert_timer <= 9'd1 &&
                            gap_under_player_work) begin
                            on_surface <= 1'b0;
                            on_platform <= 1'b0;
                            if (jump_stage == 2'd0 &&
                                !jump_started_work)
                                jump_stage <= 2'd1;
                        end
                    end
                end

                if (!obstacle_active) begin
                    if (obstacle_gap != 0) begin
                        obstacle_gap <= obstacle_gap - 1'b1;
                    end else if (terrain_active || terrain_gap == 0) begin
                        // Terrain wins a same-frame arbitration.  A short
                        // retry delay guarantees a ground obstacle is never
                        // spawned inside a platform or across a pit.
                        obstacle_gap <= 7'd12;
                    end else begin
                        random_x_work = next_lfsr(lfsr);
                        lfsr <= random_x_work;
                        obstacle_active <= 1'b1;
                        obstacle_x <= 9'd319;
                        obstacle_type <= random_x_work[1:0];
                    end
                end else if (obstacle_x <= world_speed) begin
                    obstacle_active <= 1'b0;
                    random_x_work = next_lfsr(lfsr);
                    lfsr <= random_x_work;
                    obstacle_gap <= OBSTACLE_GAP_BASE[6:0] +
                                    random_x_work[5:0];
                end else begin
                    obstacle_x <= obstacle_x - world_speed;
                end

                // A single wide course feature is enough to create vertical
                // routes while keeping collision and rendering comparisons
                // shared. terrain_x is its right edge, so platforms and gaps
                // leave the screen smoothly instead of disappearing at x=0.
                if (!terrain_active) begin
                    if (terrain_gap != 0) begin
                        terrain_gap <= terrain_gap - 1'b1;
                    end else if (obstacle_active) begin
                        // Wait until the current obstacle has fully left the
                        // course; items may still coexist with both systems.
                        terrain_gap <= 8'd12;
                    end else begin
                        terrain_type <= terrain_type + 1'b1;
                        // Only the state after HIGH is the 48-pixel narrow
                        // gap; every other feature is 64 pixels wide.
                        terrain_x <=
                            (terrain_type == `BN_TERRAIN_PLATFORM_HIGH) ?
                            10'd367 : 10'd383;
                        terrain_active <= 1'b1;
                    end
                end else if (terrain_x <= world_speed) begin
                    terrain_active <= 1'b0;
                    terrain_x <= 10'd0;
                    terrain_gap <= TERRAIN_GAP_BASE[7:0] +
                                   {1'b0, frame_counter[6:0]};
                end else begin
                    terrain_x <= terrain_x - world_speed;
                end

                scan_active <= 1'b1;
                scan_index <= 3'd0;
                scan_collision_phase <= 1'b0;
            end
        end else if (pickup_pending) begin
            // Resolve a collected item one clock after the slot scan.  The
            // register boundary keeps dynamic slot selection and the wide
            // score/state enables off the same critical path.
            pickup_pending <= 1'b0;
            last_pickup <= pickup_type_pending;
            last_pickup_valid <= 1'b1;
            collect_flash <= 5'd8;
            case (pickup_type_pending)
                `BN_ITEM_COIN: begin
                    multiplier_work = active_multiplier(1'b1);
                    delta_work = multiplier_work;
                    unbanked <= score_plus(unbanked, delta_work);
                    risk <= risk_plus(risk, 7'd2);
                    if (combo < 6'd63) combo <= combo + 1'b1;
                end
                `BN_ITEM_GOLD: begin
                    multiplier_work = active_multiplier(1'b1);
                    delta_work = multiplier_work * 5;
                    unbanked <= score_plus(unbanked, delta_work);
                    risk <= risk_plus(risk, 7'd6);
                    if (combo <= 6'd61)
                        combo <= combo + 2'd2;
                    else
                        combo <= 6'd63;
                end
                `BN_ITEM_SHIELD: shield <= 1'b1;
                `BN_ITEM_FLIGHT: begin
                    flight_timer <= 9'd300;
                    player_y_q4 <= 13'sd1280;
                    player_vy_q4 <= 11'sd0;
                    on_surface <= 1'b0;
                    on_platform <= 1'b0;
                    // Flight owns movement immediately and locks extra jumps
                    // until ordinary/inverted physics reaches a surface.
                    jump_stage <= 2'd3;
                    jump_hold_active <= 1'b0;
                end
                `BN_ITEM_MAGNET: magnet_timer <= 9'd240;
                `BN_ITEM_HEAL: begin
                    if (hp < 2'd3) hp <= hp + 1'b1;
                end
                `BN_ITEM_CLONE: clone_timer <= 9'd240;
                `BN_ITEM_GHOST: ghost_timer <= 9'd180;
                `BN_ITEM_DOUBLE: double_timer <= 9'd240;
                `BN_ITEM_PLUS: begin
                    multiplier_work = active_multiplier(1'b0);
                    delta_work = multiplier_work * 10;
                    unbanked <= score_plus(unbanked, delta_work);
                end
                `BN_ITEM_MINUS: begin
                    if (unbanked >= 20'd10)
                        unbanked <= unbanked - 20'd10;
                    else begin
                        remaining_work = 20'd10 - unbanked;
                        unbanked <= 20'd0;
                        if (banked >= remaining_work)
                            banked <= banked - remaining_work;
                        else
                            banked <= 20'd0;
                    end
                    combo <= 6'd0;
                    risk <= risk_plus(risk, 7'd8);
                end
                `BN_ITEM_MIRROR: begin
                    mirror_timer <= 9'd180;
                    risk <= risk_plus(risk, 7'd10);
                end
                `BN_ITEM_INVERT: begin
                    invert_timer <= 9'd180;
                    risk <= risk_plus(risk, 7'd12);
                    // Flight has higher movement priority.  Without flight,
                    // invert pickup anchors to its new surface and resets the
                    // two-jump budget deterministically.
                    if (flight_timer == 0) begin
                        player_y_q4 <= CEILING_Q4;
                        player_vy_q4 <= 11'sd0;
                        on_surface <= 1'b1;
                        on_platform <= 1'b0;
                        jump_stage <= 2'd0;
                        jump_hold_active <= 1'b0;
                    end
                end
                default: begin end
            endcase
        end else if (scan_active) begin
            if (!scan_collision_phase) begin
                // Phase A: move one slot and store the new coordinates.
                if (slot_valid[scan_index]) begin
                    item_x_work = slot_x[scan_index];
                    item_y_work = slot_y[scan_index];
                    target_x_work = player_x + 9'd10;
                    target_y_work = player_y + 8'd12;

                    if (magnet_timer != 0 &&
                        item_is_magnetic(slot_type[scan_index]) &&
                        {1'b0, item_x_work} + 10'd92 >
                            {1'b0, target_x_work} &&
                        {1'b0, item_x_work} <
                            {1'b0, target_x_work} + 10'd92 &&
                        {1'b0, item_y_work} + 9'd92 >
                            {1'b0, target_y_work} &&
                        {1'b0, item_y_work} <
                            {1'b0, target_y_work} + 9'd92) begin
                        if (item_x_work + 1 < target_x_work)
                            item_x_work = item_x_work + 9'd2;
                        else if (item_x_work > target_x_work + 1 &&
                                 item_x_work >= 9'd2)
                            item_x_work = item_x_work - 9'd2;
                        if (item_y_work + 1 < target_y_work)
                            item_y_work = item_y_work + 8'd2;
                        else if (item_y_work > target_y_work + 1 &&
                                 item_y_work >= 8'd2)
                            item_y_work = item_y_work - 8'd2;
                        // Once attracted off the road it behaves like a
                        // regular collectible instead of snapping back down.
                        if (scan_slot_grounded)
                            ground_slot_valid <= 1'b0;
                    end else if (scan_slot_grounded) begin
                        item_y_work = 8'd192;
                        if (item_x_work > world_speed)
                            item_x_work = item_x_work - world_speed;
                        else
                            item_x_work = 9'd0;
                        if (terrain_active && terrain_type[1] &&
                            {1'b0, item_x_work} + 10'd4 >=
                                terrain_left &&
                            {1'b0, item_x_work} + 10'd4 < terrain_x) begin
                            // Road food obeys the hole too.  It becomes an
                            // ordinary falling item instead of hovering over
                            // empty space or requiring another object class.
                            ground_slot_valid <= 1'b0;
                            item_y_work = 8'd194;
                        end
                    end else begin
                        if (item_y_work < 8'd238)
                            item_y_work = item_y_work + 8'd2;
                        else
                            item_y_work = 8'd239;
                        if (!frame_counter[0] && item_x_work != 0)
                            item_x_work = item_x_work - 1'b1;
                    end

                    slot_x[scan_index] <= item_x_work;
                    slot_y[scan_index] <= item_y_work;
                end
                scan_collision_phase <= 1'b1;
            end else begin
                // Phase B: collide using the coordinates registered in phase A.
                // This removes magnet/movement selection from slot_valid's CE.
                scan_collision_phase <= 1'b0;
                if (slot_valid[scan_index]) begin
                    if (slot_x[scan_index] < player_x + `BN_PLAYER_W &&
                        slot_x[scan_index] + 9'd8 > player_x &&
                        slot_y[scan_index] < player_y + `BN_PLAYER_H &&
                        slot_y[scan_index] + 8'd8 > player_y) begin
                        slot_valid[scan_index] <= 1'b0;
                        if (scan_slot_grounded)
                            ground_slot_valid <= 1'b0;
                        pickup_pending <= 1'b1;
                        pickup_type_pending <= slot_type[scan_index];
                    end else if (slot_y[scan_index] > 8'd208 ||
                                 slot_x[scan_index] == 0) begin
                        if (slot_type[scan_index] == `BN_ITEM_COIN ||
                            slot_type[scan_index] == `BN_ITEM_GOLD)
                            combo <= 6'd0;
                        slot_valid[scan_index] <= 1'b0;
                        if (scan_slot_grounded)
                            ground_slot_valid <= 1'b0;
                    end
                end

                if (scan_index == 3'd7) begin
                    scan_active <= 1'b0;
                    resolve_pending <= 1'b1;
                end else begin
                    scan_index <= scan_index + 1'b1;
                end
            end
        end else if (resolve_pending) begin
            resolve_pending <= 1'b0;
            spawn_pending <= 1'b1;

            // Express the same inset AABB as signed center-to-origin deltas.
            // The original inequalities are:
            //   player_x + 2  < obstacle_x + width
            //   player_x + 18 > obstacle_x
            //   player_y + 2  < obstacle_y + height
            //   player_y + 23 > obstacle_y
            // which reduce exactly to:
            //   -18 < dx < width-2
            //   -23 < dy < height-2
            // Keeping fixed geometry in this case table avoids dynamic
            // obstacle_x+width and obstacle_y+height adders in the resolver.
            case (obstacle_type)
                2'd0: begin
                    obstacle_dx_max_work = 10'sd16;
                    obstacle_dy_max_work = 9'sd16;
                    obstacle_y_work = 8'd190;
                end
                2'd1: begin
                    obstacle_dx_max_work = 10'sd18;
                    obstacle_dy_max_work = 9'sd10;
                    obstacle_y_work = 8'd196;
                end
                2'd2: begin
                    obstacle_dx_max_work = 10'sd12;
                    obstacle_dy_max_work = 9'sd28;
                    obstacle_y_work = 8'd178;
                end
                default: begin
                    obstacle_dx_max_work = 10'sd26;
                    obstacle_dy_max_work = 9'sd12;
                    obstacle_y_work = 8'd148;
                end
            endcase
            if (invert_timer != 0)
                obstacle_y_work = 8'd54;
            obstacle_dx_work =
                $signed({1'b0, player_x}) -
                $signed({1'b0, obstacle_x});
            obstacle_dy_work =
                $signed({1'b0, player_y}) -
                $signed({1'b0, obstacle_y_work});
            obstacle_hit_work = obstacle_active &&
                obstacle_dx_work > -10'sd18 &&
                obstacle_dx_work < obstacle_dx_max_work &&
                obstacle_dy_work > -9'sd23 &&
                obstacle_dy_work < obstacle_dy_max_work;

            if (mode == `BN_STATE_PLAY &&
                (fall_pending || obstacle_hit_work)) begin
                // One resolver owns both pits and obstacle impacts.  This is
                // intentionally shared hardware: the expensive score/HP/timer
                // update below is synthesized once, not once per hazard type.
                hazard_ignored_work =
                    fall_pending ? (inv_timer != 0) :
                    (flight_timer != 0 || ghost_timer != 0 ||
                     inv_timer != 0);

                if (fall_pending) begin
                    // Pits always move the player back to a safe runway.
                    // Ghost only bypasses obstacles; it does not bypass pits.
                    fall_pending <= 1'b0;
                    terrain_active <= 1'b0;
                    terrain_x <= 10'd0;
                    terrain_gap <= TERRAIN_GAP_BASE[7:0];
                    player_x <= 9'd52;
                    player_y_q4 <= GROUND_Q4;
                    player_vy_q4 <= 11'sd0;
                    on_surface <= 1'b1;
                    on_platform <= 1'b0;
                    jump_stage <= 2'd0;
                    jump_hold_active <= 1'b0;
                end

                if (hazard_ignored_work) begin
                    // An ignored obstacle stays active.  An invulnerable pit
                    // still executes the safe-position recovery above.
                end else if (shield) begin
                    shield <= 1'b0;
                    hit_flash <= 5'd10;
                    if (!fall_pending)
                        obstacle_active <= 1'b0;
                end else begin
                    lost_work = unbanked >> 1;
                    unbanked <= unbanked - lost_work;
                    if (lost_work >= 20'd3)
                        scatter_remaining <= 2'd3;
                    else
                        scatter_remaining <= lost_work[1:0];
                    combo <= 6'd0;
                    risk <= (risk > 7'd24) ? risk - 7'd24 : 7'd0;
                    inv_timer <= 7'd60;
                    hit_flash <= 5'd18;
                    if (!fall_pending)
                        obstacle_active <= 1'b0;
                    if (hp <= 2'd1) begin
                        hp <= 2'd0;
                        mode <= `BN_STATE_OVER;
                        unbanked <= 20'd0;
                        risk <= 7'd0;
                        flight_timer <= 9'd0;
                        magnet_timer <= 9'd0;
                        clone_timer <= 9'd0;
                        ghost_timer <= 9'd0;
                        double_timer <= 9'd0;
                        mirror_timer <= 9'd0;
                        invert_timer <= 9'd0;
                        jump_stage <= 2'd0;
                        jump_hold_active <= 1'b0;
                        on_platform <= 1'b0;
                        fall_pending <= 1'b0;
                    end else begin
                        hp <= hp - 1'b1;
                    end
                end
            end
        end else if (spawn_pending) begin
            spawn_pending <= 1'b0;
            if (mode == `BN_STATE_PLAY && free_found) begin
                if (scatter_remaining != 0) begin
                    slot_valid[free_index] <= 1'b1;
                    slot_scattered[free_index] <= 1'b1;
                    if (player_x + 9'd6 + scatter_remaining * 9'd9 >
                        9'd310)
                        slot_x[free_index] <= 9'd310;
                    else
                        slot_x[free_index] <=
                            player_x + 9'd6 + scatter_remaining * 9'd9;
                    if (player_y > scatter_remaining * 8'd5 + 8'd20)
                        slot_y[free_index] <=
                            player_y - scatter_remaining * 8'd5;
                    else
                        slot_y[free_index] <= 8'd24;
                    slot_type[free_index] <= `BN_ITEM_COIN;
                    scatter_remaining <= scatter_remaining - 1'b1;
                end else if (spawn_counter != 0) begin
                    spawn_counter <= spawn_counter - 1'b1;
                end else begin
                    random_x_work = next_lfsr(lfsr);
                    random_type_work = next_lfsr(random_x_work);
                    lfsr <= random_type_work;
                    slot_valid[free_index] <= 1'b1;
                    slot_scattered[free_index] <= 1'b0;
                    if (!has_grounded && random_x_work[1:0] == 2'b00) begin
                        // One road collectible at a time keeps the ground lane
                        // readable and guarantees the 3-descriptor scanline
                        // budget cannot be flooded by same-row objects.
                        ground_slot_valid <= 1'b1;
                        ground_slot_index <= free_index;
                        slot_x[free_index] <= 9'd310;
                        slot_y[free_index] <= 8'd192;
                        case (random_type_work[2:1])
                            2'd0: slot_type[free_index] <= `BN_ITEM_PLUS;
                            2'd1: slot_type[free_index] <= `BN_ITEM_GOLD;
                            default:
                                slot_type[free_index] <= `BN_ITEM_COIN;
                        endcase
                    end else begin
                        slot_x[free_index] <=
                            9'd36 + random_x_work[7:0];
                        slot_y[free_index] <=
                            8'd22 + {random_x_work[15:13], 1'b0};
                        if (flight_timer != 0)
                            slot_type[free_index] <=
                                (random_type_work[1:0] == 0) ?
                                `BN_ITEM_GOLD : `BN_ITEM_COIN;
                        else
                            slot_type[free_index] <=
                                spawn_type_for(random_type_work[4:0]);
                    end

                    // Two- or three-item rain bursts, separated by one empty
                    // frame, then a 16..31 frame breathing interval.
                    if (rain_burst_remaining != 0) begin
                        if (rain_burst_remaining == 1) begin
                            rain_burst_remaining <= 2'd0;
                            spawn_counter <=
                                7'd16 + {3'd0, random_type_work[8:5]};
                        end else begin
                            rain_burst_remaining <=
                                rain_burst_remaining - 1'b1;
                            spawn_counter <= 7'd1;
                        end
                    end else begin
                        rain_burst_remaining <=
                            random_type_work[5] ? 2'd2 : 2'd1;
                        spawn_counter <= 7'd1;
                    end
                end
            end else if (mode == `BN_STATE_PLAY &&
                         scatter_remaining == 0 &&
                         spawn_counter != 0) begin
                spawn_counter <= spawn_counter - 1'b1;
            end
        end
    end
endmodule
