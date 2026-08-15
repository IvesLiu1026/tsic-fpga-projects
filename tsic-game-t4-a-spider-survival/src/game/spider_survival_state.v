`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module spider_survival_state #(
    parameter integer FPS                    = 60,
    parameter integer RUN_SECONDS            = 60,
    parameter integer SPIDER_SECONDS         = 12,
    parameter integer MAX_OBJ                = 4,
    parameter integer START_SPAWN_FRAMES     = 36,
    parameter integer SPAWN_BASE_FRAMES      = 54,
    parameter integer SPAWN_STEP_FRAMES      = 8,
    parameter integer DIFFICULTY_SECONDS     = 15,
    parameter integer PETER_MOVE_STEP        = 4,
    parameter integer JUMP_FRAMES            = 20,
    parameter integer JUMP_STEP              = 4
) (
    input  wire                     clk,
    input  wire                     resetn,
    input  wire                     frame_tick,
    input  wire                     btn_left,
    input  wire                     btn_action,
    input  wire                     btn_right,
    output wire [1:0]               game_state,
    output wire                     mode_spider,
    output wire [8:0]               player_x,
    output wire [7:0]               player_y,
    output wire [15:0]              score,
    output wire [6:0]               time_left,
    output wire [2:0]               health,
    output wire                     shield_on,
    output wire [3:0]               hormone,
    output wire [5:0]               combo,
    output wire [7:0]               obstacle_count,
    output wire [1:0]               aim_step,
    output wire [5:0]               web_charge,
    output wire                     web_attached,
    output wire [8:0]               anchor_x,
    output wire [7:0]               anchor_y,
    output wire [6:0]               spider_time,
    output wire [MAX_OBJ-1:0]       obj_valid_bus,
    output wire [MAX_OBJ*3-1:0]     obj_kind_bus,
    output wire [MAX_OBJ*9-1:0]     obj_x_bus,
    output wire [MAX_OBJ*8-1:0]     obj_y_bus,
    output wire                     hit_pulse,
    output wire                     pickup_pulse,
    output wire                     mode_pulse
);
    reg [1:0]  game_state_reg;
    reg        mode_spider_reg;
    reg [8:0]  player_x_reg;
    reg [7:0]  player_y_reg;
    reg [15:0] score_reg;
    reg [6:0]  time_left_reg;
    reg [2:0]  health_reg;
    reg        shield_on_reg;
    reg [3:0]  hormone_reg;
    reg [5:0]  combo_reg;
    reg [7:0]  obstacle_count_reg;
    reg [1:0]  aim_step_reg;
    reg [5:0]  web_charge_reg;
    reg        web_attached_reg;
    reg [8:0]  attached_anchor_x;
    reg [7:0]  attached_anchor_y;
    reg [6:0]  spider_time_reg;
    reg        hit_pulse_reg;
    reg        pickup_pulse_reg;
    reg        mode_pulse_reg;

    reg        obj_valid [0:MAX_OBJ-1];
    reg [2:0]  obj_kind  [0:MAX_OBJ-1];
    reg [8:0]  obj_x     [0:MAX_OBJ-1];
    reg [7:0]  obj_y     [0:MAX_OBJ-1];

    assign game_state       = game_state_reg;
    assign mode_spider      = mode_spider_reg;
    assign player_x         = player_x_reg;
    assign player_y         = player_y_reg;
    assign score            = score_reg;
    assign time_left        = time_left_reg;
    assign health           = health_reg;
    assign shield_on        = shield_on_reg;
    assign hormone          = hormone_reg;
    assign combo            = combo_reg;
    assign obstacle_count   = obstacle_count_reg;
    assign aim_step         = aim_step_reg;
    assign web_charge       = web_charge_reg;
    assign web_attached     = web_attached_reg;
    assign spider_time      = spider_time_reg;
    assign hit_pulse        = hit_pulse_reg;
    assign pickup_pulse     = pickup_pulse_reg;
    assign mode_pulse       = mode_pulse_reg;

    genvar g;
    generate
        for (g = 0; g < MAX_OBJ; g = g + 1) begin : pack_objects
            assign obj_valid_bus[g]         = obj_valid[g];
            assign obj_kind_bus[g*3 +: 3]   = obj_kind[g];
            assign obj_x_bus[g*9 +: 9]      = obj_x[g];
            assign obj_y_bus[g*8 +: 8]      = obj_y[g];
        end
    endgenerate

    reg prev_left;
    reg prev_action;
    reg prev_right;
    wire left_rise   = btn_left   && !prev_left;
    wire action_rise = btn_action && !prev_action;
    wire action_fall = !btn_action && prev_action;
    wire right_rise  = btn_right  && !prev_right;

    reg [5:0] jump_timer;
    reg [5:0] web_phase;
    reg [1:0] web_radius_step;
    reg [15:0] run_subframe;
    reg [15:0] spider_subframe;
    reg [6:0] difficulty_seconds_count;
    reg [1:0] difficulty;
    reg [15:0] spawn_clock;
    reg [4:0] pattern_id;

    wire [2:0] pattern_kind;
    wire [8:0] pattern_x;
    wire [7:0] pattern_y;
    spider_survival_spawn_pattern u_spawn_pattern (
        .pattern_id(pattern_id),
        .mode_spider(mode_spider_reg),
        .difficulty(difficulty),
        .kind(pattern_kind),
        .spawn_x(pattern_x),
        .spawn_y(pattern_y)
    );

    function [8:0] aim_anchor_x;
        input [1:0] step;
        begin
            case (step)
                2'd0: aim_anchor_x = 9'd112;
                2'd1: aim_anchor_x = 9'd144;
                2'd2: aim_anchor_x = 9'd176;
                default: aim_anchor_x = 9'd208;
            endcase
        end
    endfunction

    function [7:0] aim_anchor_y;
        input [1:0] step;
        begin
            case (step)
                2'd0: aim_anchor_y = 8'd64;
                2'd1: aim_anchor_y = 8'd48;
                2'd2: aim_anchor_y = 8'd36;
                default: aim_anchor_y = 8'd28;
            endcase
        end
    endfunction

    assign anchor_x = web_attached_reg ? attached_anchor_x :
                      aim_anchor_x(aim_step_reg);
    assign anchor_y = web_attached_reg ? attached_anchor_y :
                      aim_anchor_y(aim_step_reg);

    // One folded phase and four shift/add radii form a deliberately coarse
    // pendulum.  The table-like cases are stable and require no runtime trig.
    reg signed [7:0]  swing_tri;
    reg signed [9:0]  swing_scaled;
    reg [7:0]         swing_abs;
    reg signed [10:0] pendulum_x_math;
    reg [9:0]         pendulum_y_math;
    reg [8:0]         pendulum_x_next;
    reg [7:0]         pendulum_y_next;
    always @* begin
        if (web_phase < 6'd32)
            swing_tri = $signed({1'b0, web_phase[4:0]}) - 8'sd16;
        else
            swing_tri = 8'sd47 - $signed({2'b00, web_phase});

        if (swing_tri < 0)
            swing_abs = -swing_tri;
        else
            swing_abs = swing_tri;

        case (web_radius_step)
            2'd0: swing_scaled = swing_tri;
            2'd1: swing_scaled = swing_tri + (swing_tri >>> 1);
            2'd2: swing_scaled = swing_tri <<< 1;
            default: swing_scaled = (swing_tri <<< 1) + (swing_tri >>> 1);
        endcase

        pendulum_x_math = $signed({1'b0, attached_anchor_x}) + swing_scaled;
        pendulum_y_math = {2'b00, attached_anchor_y} + 10'd44 +
                          ({8'd0, web_radius_step} << 3) -
                          ({2'b00, swing_abs} >> 1);

        if (pendulum_x_math < 11'sd8)
            pendulum_x_next = 9'd8;
        else if (pendulum_x_math > 11'sd288)
            pendulum_x_next = 9'd288;
        else
            pendulum_x_next = pendulum_x_math[8:0];

        if (pendulum_y_math > 10'd188)
            pendulum_y_next = 8'd188;
        else
            pendulum_y_next = pendulum_y_math[7:0];
    end

    function [6:0] pickup_reward;
        input [5:0] combo_in;
        input       spider_in;
        reg [1:0] tier;
        reg [6:0] base;
        begin
            if (combo_in >= 6'd9)
                tier = 2'd3;
            else if (combo_in >= 6'd6)
                tier = 2'd2;
            else if (combo_in >= 6'd3)
                tier = 2'd1;
            else
                tier = 2'd0;
            base = 7'd10 + ({5'd0, tier} << 3) + ({5'd0, tier} << 1);
            pickup_reward = spider_in ? (base << 1) : base;
        end
    endfunction

    function [7:0] spawn_interval;
        input [1:0] difficulty_in;
        integer value;
        begin
            case (difficulty_in)
                2'd0: value = SPAWN_BASE_FRAMES;
                2'd1: value = SPAWN_BASE_FRAMES - SPAWN_STEP_FRAMES;
                2'd2: value = SPAWN_BASE_FRAMES - (2 * SPAWN_STEP_FRAMES);
                default: value = SPAWN_BASE_FRAMES - (3 * SPAWN_STEP_FRAMES);
            endcase
            if (value < 4)
                value = 4;
            spawn_interval = value;
        end
    endfunction

    wire [3:0] object_speed = 4'd2 + {2'b00, difficulty};

    reg       free_found;
    reg [2:0] free_index;
    integer f;
    always @* begin
        free_found = 1'b0;
        free_index = 3'd0;
        for (f = 0; f < MAX_OBJ; f = f + 1) begin
            if (!free_found && !obj_valid[f]) begin
                free_found = 1'b1;
                free_index = f[2:0];
            end
        end
    end

    // Object/player collision is scanned over four pixel clocks between game
    // frames.  Both classes remember their lowest slot; commit selects hazard
    // first, so a same-frame web can never heal or score through damage.
    reg       scan_active;
    reg [2:0] scan_index;
    reg       scan_hazard_found;
    reg [2:0] scan_hazard_slot;
    reg       scan_pickup_found;
    reg [2:0] scan_pickup_slot;
    reg       scan_results_ready;

    // Renderer and gameplay share the complete 24x24 atlas footprint. This
    // intentionally generous first-playable hitbox avoids visible-but-dead
    // pickup halves and invisible hazard tails.
    wire [9:0] scan_obj_right = {1'b0, obj_x[scan_index]} + 10'd24;
    wire [8:0] scan_obj_bottom = {1'b0, obj_y[scan_index]} + 9'd24;
    wire [9:0] scan_player_right = {1'b0, player_x_reg} + `SS_PLAYER_W;
    wire [8:0] scan_player_bottom = {1'b0, player_y_reg} + `SS_PLAYER_H;
    wire scan_overlap = obj_valid[scan_index] &&
                        ({1'b0, obj_x[scan_index]} < scan_player_right) &&
                        ({1'b0, player_x_reg} < scan_obj_right) &&
                        ({1'b0, obj_y[scan_index]} < scan_player_bottom) &&
                        ({1'b0, player_y_reg} < scan_obj_bottom);

    wire commit_hazard = scan_results_ready && scan_hazard_found;
    wire commit_pickup = scan_results_ready && !scan_hazard_found &&
                         scan_pickup_found;
    wire commit_emblem = commit_pickup &&
                         (obj_kind[scan_pickup_slot] == `SS_OBJ_EMBLEM);
    wire fatal_hazard_now = commit_hazard && !shield_on_reg &&
                            (health_reg <= 3'd1);
    wire run_expire_now = (run_subframe == (FPS - 1)) &&
                          (time_left_reg <= 7'd1);
    wire spider_expire_now = mode_spider_reg && !commit_emblem &&
                             (spider_subframe == (FPS - 1)) &&
                             (spider_time_reg <= 7'd1);
    wire [6:0] current_pickup_reward =
        pickup_reward(combo_reg, mode_spider_reg);

    integer i;
    always @(posedge clk) begin
        if (!resetn) begin
            game_state_reg          <= `SS_STATE_TITLE;
            mode_spider_reg         <= 1'b0;
            player_x_reg            <= 9'd40;
            player_y_reg            <= `SS_GROUND_Y;
            score_reg               <= 16'd0;
            time_left_reg           <= RUN_SECONDS;
            health_reg              <= 3'd3;
            shield_on_reg           <= 1'b0;
            hormone_reg             <= 4'd0;
            combo_reg               <= 6'd0;
            obstacle_count_reg      <= 8'd0;
            aim_step_reg            <= 2'd1;
            web_charge_reg          <= 6'd0;
            web_attached_reg        <= 1'b0;
            attached_anchor_x       <= 9'd144;
            attached_anchor_y       <= 8'd48;
            spider_time_reg         <= 7'd0;
            hit_pulse_reg           <= 1'b0;
            pickup_pulse_reg        <= 1'b0;
            mode_pulse_reg          <= 1'b0;
            prev_left               <= 1'b0;
            prev_action             <= 1'b0;
            prev_right              <= 1'b0;
            jump_timer              <= 6'd0;
            web_phase               <= 6'd0;
            web_radius_step         <= 2'd0;
            run_subframe            <= 16'd0;
            spider_subframe         <= 16'd0;
            difficulty_seconds_count<= 7'd0;
            difficulty              <= 2'd0;
            spawn_clock             <= START_SPAWN_FRAMES;
            pattern_id              <= 5'd0;
            scan_active             <= 1'b0;
            scan_index              <= 3'd0;
            scan_hazard_found       <= 1'b0;
            scan_hazard_slot        <= 3'd0;
            scan_pickup_found       <= 1'b0;
            scan_pickup_slot        <= 3'd0;
            scan_results_ready      <= 1'b0;
            for (i = 0; i < MAX_OBJ; i = i + 1) begin
                obj_valid[i] <= 1'b0;
                obj_kind[i]  <= `SS_OBJ_WEB;
                obj_x[i]     <= 9'd0;
                obj_y[i]     <= 8'd0;
            end
        end else if (!frame_tick) begin
            if (scan_active) begin
                if (scan_overlap) begin
                    if ((obj_kind[scan_index] >= `SS_OBJ_CAR) &&
                        !scan_hazard_found) begin
                        scan_hazard_found <= 1'b1;
                        scan_hazard_slot  <= scan_index;
                    end else if ((obj_kind[scan_index] < `SS_OBJ_CAR) &&
                                 !scan_pickup_found) begin
                        scan_pickup_found <= 1'b1;
                        scan_pickup_slot  <= scan_index;
                    end
                end

                if (scan_index == (MAX_OBJ - 1)) begin
                    scan_active        <= 1'b0;
                    scan_results_ready <= 1'b1;
                end else begin
                    scan_index <= scan_index + 3'd1;
                end
            end
        end else begin
            prev_left         <= btn_left;
            prev_action       <= btn_action;
            prev_right        <= btn_right;
            hit_pulse_reg     <= 1'b0;
            pickup_pulse_reg  <= 1'b0;
            mode_pulse_reg    <= 1'b0;
            scan_active       <= 1'b0;
            scan_index        <= 3'd0;
            scan_hazard_found <= 1'b0;
            scan_hazard_slot  <= 3'd0;
            scan_pickup_found <= 1'b0;
            scan_pickup_slot  <= 3'd0;
            scan_results_ready<= 1'b0;

            if (game_state_reg == `SS_STATE_TITLE) begin
                if (action_rise) begin
                    game_state_reg           <= `SS_STATE_PLAY;
                    mode_spider_reg          <= 1'b0;
                    player_x_reg             <= 9'd40;
                    player_y_reg             <= `SS_GROUND_Y;
                    score_reg                <= 16'd0;
                    time_left_reg            <= RUN_SECONDS;
                    health_reg               <= 3'd3;
                    shield_on_reg            <= 1'b0;
                    hormone_reg              <= 4'd0;
                    combo_reg                <= 6'd0;
                    obstacle_count_reg       <= 8'd0;
                    aim_step_reg             <= 2'd1;
                    web_charge_reg           <= 6'd0;
                    web_attached_reg         <= 1'b0;
                    spider_time_reg          <= 7'd0;
                    jump_timer               <= 6'd0;
                    web_phase                <= 6'd0;
                    web_radius_step          <= 2'd0;
                    run_subframe             <= 16'd0;
                    spider_subframe          <= 16'd0;
                    difficulty_seconds_count <= 7'd0;
                    difficulty               <= 2'd0;
                    spawn_clock              <= START_SPAWN_FRAMES;
                    pattern_id               <= 5'd0;
                    for (i = 0; i < MAX_OBJ; i = i + 1)
                        obj_valid[i] <= 1'b0;
                end
            end else if (game_state_reg == `SS_STATE_RESULT) begin
                mode_spider_reg   <= 1'b0;
                web_charge_reg   <= 6'd0;
                web_attached_reg <= 1'b0;
                spider_time_reg  <= 7'd0;
                if (action_rise) begin
                    game_state_reg           <= `SS_STATE_PLAY;
                    player_x_reg             <= 9'd40;
                    player_y_reg             <= `SS_GROUND_Y;
                    score_reg                <= 16'd0;
                    time_left_reg            <= RUN_SECONDS;
                    health_reg               <= 3'd3;
                    shield_on_reg            <= 1'b0;
                    hormone_reg              <= 4'd0;
                    combo_reg                <= 6'd0;
                    obstacle_count_reg       <= 8'd0;
                    aim_step_reg             <= 2'd1;
                    jump_timer               <= 6'd0;
                    web_phase                <= 6'd0;
                    web_radius_step          <= 2'd0;
                    run_subframe             <= 16'd0;
                    spider_subframe          <= 16'd0;
                    difficulty_seconds_count <= 7'd0;
                    difficulty               <= 2'd0;
                    spawn_clock              <= START_SPAWN_FRAMES;
                    pattern_id               <= 5'd0;
                    for (i = 0; i < MAX_OBJ; i = i + 1)
                        obj_valid[i] <= 1'b0;
                end
            end else begin
                // Motion is applied first; a collision removal or transition
                // below is later in this block and therefore wins the frame.
                for (i = 0; i < MAX_OBJ; i = i + 1) begin
                    if (obj_valid[i]) begin
                        if (obj_kind[i] == `SS_OBJ_BILLBOARD) begin
                            if (obj_y[i] >= 8'd220)
                                obj_valid[i] <= 1'b0;
                            else
                                obj_y[i] <= obj_y[i] + object_speed;
                        end else begin
                            if (obj_x[i] <= object_speed)
                                obj_valid[i] <= 1'b0;
                            else
                                obj_x[i] <= obj_x[i] - object_speed;
                        end
                    end
                end

                if (!mode_spider_reg) begin
                    if (btn_left && !btn_right) begin
                        if (player_x_reg > (9'd8 + PETER_MOVE_STEP))
                            player_x_reg <= player_x_reg - PETER_MOVE_STEP;
                        else
                            player_x_reg <= 9'd8;
                    end else if (btn_right && !btn_left) begin
                        if (player_x_reg < (9'd288 - PETER_MOVE_STEP))
                            player_x_reg <= player_x_reg + PETER_MOVE_STEP;
                        else
                            player_x_reg <= 9'd288;
                    end

                    if (action_rise && (jump_timer == 0))
                        jump_timer <= JUMP_FRAMES;

                    if (jump_timer != 0) begin
                        jump_timer <= jump_timer - 6'd1;
                        if (jump_timer == 6'd1) begin
                            player_y_reg <= `SS_GROUND_Y;
                        end else if (jump_timer > (JUMP_FRAMES / 2)) begin
                            if (player_y_reg > JUMP_STEP)
                                player_y_reg <= player_y_reg - JUMP_STEP;
                            else
                                player_y_reg <= 8'd0;
                        end else if (player_y_reg < (`SS_GROUND_Y - JUMP_STEP)) begin
                            player_y_reg <= player_y_reg + JUMP_STEP;
                        end else begin
                            player_y_reg <= `SS_GROUND_Y;
                        end
                    end
                end else begin
                    if (left_rise && !right_rise && (aim_step_reg != 0))
                        aim_step_reg <= aim_step_reg - 2'd1;
                    else if (right_rise && !left_rise && (aim_step_reg != 3))
                        aim_step_reg <= aim_step_reg + 2'd1;

                    if (web_attached_reg && !btn_action) begin
                        web_phase    <= web_phase + 6'd1;
                        // Slew toward the pendulum instead of teleporting from
                        // street height to the first arc sample on release.
                        // Once caught up, the 8 px/frame cap is faster than the
                        // LUT motion and follows it without visible lag.
                        if ({1'b0,player_x_reg} + 10'd8 <
                            {1'b0,pendulum_x_next})
                            player_x_reg <= player_x_reg + 9'd8;
                        else if ({1'b0,pendulum_x_next} + 10'd8 <
                                 {1'b0,player_x_reg})
                            player_x_reg <= player_x_reg - 9'd8;
                        else
                            player_x_reg <= pendulum_x_next;
                        if ({1'b0,player_y_reg} + 9'd8 <
                            {1'b0,pendulum_y_next})
                            player_y_reg <= player_y_reg + 8'd8;
                        else if ({1'b0,pendulum_y_next} + 9'd8 <
                                 {1'b0,player_y_reg})
                            player_y_reg <= player_y_reg - 8'd8;
                        else
                            player_y_reg <= pendulum_y_next;
                    end

                    if (btn_action) begin
                        web_attached_reg <= 1'b0;
                        if (action_rise)
                            web_charge_reg <= 6'd1;
                        else if (web_charge_reg < 6'd31)
                            web_charge_reg <= web_charge_reg + 6'd1;
                    end else if (action_fall && (web_charge_reg != 0)) begin
                        if (web_charge_reg < 6'd8)
                            web_radius_step <= 2'd0;
                        else if (web_charge_reg < 6'd16)
                            web_radius_step <= 2'd1;
                        else if (web_charge_reg < 6'd24)
                            web_radius_step <= 2'd2;
                        else
                            web_radius_step <= 2'd3;
                        attached_anchor_x <= aim_anchor_x(aim_step_reg);
                        attached_anchor_y <= aim_anchor_y(aim_step_reg);
                        web_phase         <= 6'd0;
                        web_charge_reg    <= 6'd0;
                        web_attached_reg  <= 1'b1;
                    end
                end

                // Hazard always owns the frame.  A colliding pickup remains
                // for the next scan and cannot reward through shield damage.
                if (commit_hazard) begin
                    obj_valid[scan_hazard_slot] <= 1'b0;
                    hit_pulse_reg               <= 1'b1;
                    combo_reg                   <= 6'd0;
                    if (mode_spider_reg) begin
                        if (score_reg <= 16'd40)
                            score_reg <= 16'd0;
                        else
                            score_reg <= score_reg - 16'd40;
                    end else begin
                        if (score_reg <= 16'd20)
                            score_reg <= 16'd0;
                        else
                            score_reg <= score_reg - 16'd20;
                    end

                    if (shield_on_reg) begin
                        shield_on_reg <= 1'b0;
                    end else if (health_reg > 3'd1) begin
                        health_reg <= health_reg - 3'd1;
                    end else begin
                        health_reg     <= 3'd0;
                        game_state_reg <= `SS_STATE_RESULT;
                    end
                end else if (commit_pickup) begin
                    obj_valid[scan_pickup_slot] <= 1'b0;
                    pickup_pulse_reg            <= 1'b1;
                    if (obj_kind[scan_pickup_slot] == `SS_OBJ_WEB) begin
                        if (score_reg >
                            (16'hffff - current_pickup_reward))
                            score_reg <= 16'hffff;
                        else
                            score_reg <= score_reg + current_pickup_reward;
                        if (combo_reg != 6'h3f)
                            combo_reg <= combo_reg + 6'd1;

                        if (hormone_reg == 4'd7) begin
                            hormone_reg <= 4'd0;
                            if (health_reg < 3'd3)
                                health_reg <= health_reg + 3'd1;
                            else
                                shield_on_reg <= 1'b1;
                        end else begin
                            hormone_reg <= hormone_reg + 4'd1;
                        end
                    end else begin
                        mode_spider_reg   <= 1'b1;
                        spider_time_reg   <= SPIDER_SECONDS;
                        spider_subframe   <= 16'd0;
                        mode_pulse_reg    <= 1'b1;
                        player_x_reg      <= 9'd160;
                        player_y_reg      <= 8'd176;
                        aim_step_reg      <= 2'd1;
                        web_charge_reg    <= 6'd0;
                        web_attached_reg  <= 1'b0;
                        web_phase         <= 6'd0;
                        jump_timer        <= 6'd0;
                        for (i = 0; i < MAX_OBJ; i = i + 1)
                            obj_valid[i] <= 1'b0;
                    end
                end

                // Run and mode clocks freeze outside PLAY.  An emblem refresh
                // suppresses this frame's Spider decrement.
                if (run_subframe == (FPS - 1)) begin
                    run_subframe <= 16'd0;
                    if (time_left_reg <= 7'd1) begin
                        time_left_reg    <= 7'd0;
                        game_state_reg   <= `SS_STATE_RESULT;
                        mode_spider_reg  <= 1'b0;
                        spider_time_reg  <= 7'd0;
                        web_charge_reg   <= 6'd0;
                        web_attached_reg <= 1'b0;
                        for (i = 0; i < MAX_OBJ; i = i + 1)
                            obj_valid[i] <= 1'b0;
                    end else begin
                        time_left_reg <= time_left_reg - 7'd1;
                        if (difficulty_seconds_count ==
                            (DIFFICULTY_SECONDS - 1)) begin
                            difficulty_seconds_count <= 7'd0;
                            if (difficulty != 2'd3)
                                difficulty <= difficulty + 2'd1;
                        end else begin
                            difficulty_seconds_count <=
                                difficulty_seconds_count + 7'd1;
                        end
                    end
                end else begin
                    run_subframe <= run_subframe + 16'd1;
                end

                if (mode_spider_reg && !commit_emblem) begin
                    if (spider_subframe == (FPS - 1)) begin
                        spider_subframe <= 16'd0;
                        if (spider_time_reg <= 7'd1) begin
                            mode_spider_reg  <= 1'b0;
                            spider_time_reg  <= 7'd0;
                            web_charge_reg   <= 6'd0;
                            web_attached_reg <= 1'b0;
                            player_y_reg     <= `SS_GROUND_Y;
                            jump_timer       <= 6'd0;
                            for (i = 0; i < MAX_OBJ; i = i + 1)
                                obj_valid[i] <= 1'b0;
                        end else begin
                            spider_time_reg <= spider_time_reg - 7'd1;
                        end
                    end else begin
                        spider_subframe <= spider_subframe + 16'd1;
                    end
                end

                // Spawn is last and is skipped on any transition that clears
                // the current scene.  obstacle_count counts hazards only.
                if (!fatal_hazard_now && !run_expire_now &&
                    !commit_emblem && !spider_expire_now) begin
                    if (spawn_clock != 0) begin
                        spawn_clock <= spawn_clock - 16'd1;
                    end else if (free_found) begin
                        obj_valid[free_index] <= 1'b1;
                        obj_kind[free_index]  <= pattern_kind;
                        obj_x[free_index]     <= pattern_x;
                        obj_y[free_index]     <= pattern_y;
                        pattern_id            <= pattern_id + 5'd1;
                        spawn_clock           <= spawn_interval(difficulty);
                        if ((pattern_kind >= `SS_OBJ_CAR) &&
                            (obstacle_count_reg != 8'hff))
                            obstacle_count_reg <= obstacle_count_reg + 8'd1;
                    end
                    scan_active <= 1'b1;
                end
            end
        end
    end
endmodule
