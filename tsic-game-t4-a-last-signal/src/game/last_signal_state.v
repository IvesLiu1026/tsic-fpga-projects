`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module last_signal_state #(
    parameter integer ROWS             = `LS_ROWS,
    parameter integer HIT_DEPTH        = `LS_HIT_DEPTH,
    parameter integer START_SPAWN      = 12,
    parameter integer SPAWN_INTERVAL   = 34,
    parameter integer DEPTH_STEP_FP    = 384,
    parameter integer JUMP_FRAMES      = 36,
    parameter integer JUMP_CLEAR_MIN   = 6,
    parameter integer INVULN_FRAMES    = 60,
    parameter integer SECTOR_FRAMES    = 900,
    parameter integer SECTOR_COUNT     = 3,
    parameter integer SWITCH_MIN_DEPTH = `LS_SWITCH_MIN_DEPTH,
    parameter integer SWITCH_MAX_DEPTH = `LS_SWITCH_MAX_DEPTH
) (
    input  wire                    clk,
    input  wire                    resetn,
    input  wire                    frame_tick,
    input  wire                    left_press,
    input  wire                    action_press,
    input  wire                    right_press,

    output reg  [1:0]              state,
    output reg  [1:0]              player_lane,
    output reg  [5:0]              jump_timer,
    output reg  [1:0]              health,
    output reg  [6:0]              invuln,
    output reg  [4:0]              hit_flash,
    output reg  [4:0]              action_flash,
    output reg  [1:0]              prompt_kind,
    output reg  [2:0]              prompt_slot,
    output reg  [3:0]              chain,
    output reg  [23:0]             score,
    output reg  [23:0]             high_score,
    output reg  [15:0]             run_frames,
    output reg  [1:0]              relay_count,
    output reg  [9:0]              scroll,
    output reg signed [5:0]        curve,

    output wire [ROWS-1:0]         row_valid_bus,
    output wire [ROWS*8-1:0]       row_depth_bus,
    output wire [ROWS*3-1:0]       row_obstacle_bus,
    output wire [ROWS*3-1:0]       row_pickup_bus,
    output wire [ROWS*2-1:0]       row_kind_bus,
    output wire [ROWS-1:0]         row_switched_bus,
    output wire [ROWS*8-1:0]       row_y_bus,
    output wire [ROWS*8-1:0]       row_spread_bus,
    output wire [ROWS*4-1:0]       row_scale_bus
);
    reg        row_valid [0:ROWS-1];
    reg [16:0] row_depth_fp [0:ROWS-1];
    reg [2:0]  row_obstacle [0:ROWS-1];
    reg [2:0]  row_pickup [0:ROWS-1];
    reg [1:0]  row_kind [0:ROWS-1];
    reg        row_switched [0:ROWS-1];
    reg [7:0]  row_y [0:ROWS-1];
    reg [7:0]  row_spread [0:ROWS-1];
    reg [3:0]  row_scale [0:ROWS-1];

    genvar g;
    generate
        for (g = 0; g < ROWS; g = g + 1) begin : pack_rows
            assign row_valid_bus[g]             = row_valid[g];
            assign row_depth_bus[g*8 +: 8]      = row_depth_fp[g][15:8];
            assign row_obstacle_bus[g*3 +: 3]   = row_obstacle[g];
            assign row_pickup_bus[g*3 +: 3]     = row_pickup[g];
            assign row_kind_bus[g*2 +: 2]       = row_kind[g];
            assign row_switched_bus[g]          = row_switched[g];
            assign row_y_bus[g*8 +: 8]          = row_y[g];
            assign row_spread_bus[g*8 +: 8]     = row_spread[g];
            assign row_scale_bus[g*4 +: 4]      = row_scale[g];
        end
    endgenerate

    reg [7:0] spawn_clock;
    reg [3:0] pattern_id;
    reg [15:0] sector_frame;
    reg [7:0] chain_timer;

    wire [2:0] spawn_obstacle;
    wire [2:0] spawn_pickup;
    wire [1:0] spawn_kind;

    last_signal_spawn_pattern u_spawn_pattern (
        .pattern_id(pattern_id),
        .obstacle_mask(spawn_obstacle),
        .pickup_mask(spawn_pickup),
        .kind(spawn_kind)
    );

    // The visible context is registered once per game frame.  ACTION below
    // intentionally consumes these old registers, never a target that became
    // eligible on the very same edge.
    reg [1:0] prompt_next_kind;
    reg [2:0] prompt_next_slot;
    reg [7:0] prompt_best_depth;
    integer p;
    always @* begin
        prompt_next_kind = `LS_PROMPT_LINK;
        prompt_next_slot = 3'b111;
        prompt_best_depth = 8'd0;
        if (state == `LS_STATE_PLAY) begin
            prompt_next_kind = (jump_timer == 0) ?
                               `LS_PROMPT_JUMP : `LS_PROMPT_NONE;
            for (p = 0; p < ROWS; p = p + 1) begin
                if (row_valid[p] &&
                    (row_kind[p] == `LS_KIND_SWITCH) &&
                    !row_switched[p] &&
                    (row_depth_fp[p][15:8] >= SWITCH_MIN_DEPTH) &&
                    (row_depth_fp[p][15:8] <= SWITCH_MAX_DEPTH) &&
                    (row_depth_fp[p][15:8] >= prompt_best_depth)) begin
                    prompt_next_kind = `LS_PROMPT_SWITCH;
                    prompt_next_slot = p[2:0];
                    prompt_best_depth = row_depth_fp[p][15:8];
                end
            end
        end
    end

    integer i;
    reg [1:0] lane_for_frame;
    reg [23:0] frame_reward_seed;
    reg [4:0] frame_chain_seed;
    reg [5:0] commit_chain_sum;
    reg restart_pending;

    // A game frame launches one six-cycle row scan.  Only the registered
    // result below may update score/health/chain at the following frame_tick;
    // collision comparisons and the six-row reward tree are therefore absent
    // from the frame_tick -> visible-state timing path.
    reg        scan_active;
    reg [2:0]  scan_index;
    reg [1:0]  scan_lane;
    reg [5:0]  scan_jump_timer;
    reg        scan_invulnerable;
    reg        scan_hit_accum;
    reg [23:0] scan_reward_accum;
    reg [4:0]  scan_chain_accum;
    reg [2:0]  scan_free_slot;
    reg        scan_spawn_request;
    reg        scan_post_pending;
    reg [2:0]  post_free_slot;

    reg        scan_results_ready;
    reg        scan_result_hit;
    reg [23:0] scan_result_reward;
    reg [4:0]  scan_result_chain;

    reg        project_kick;
    reg [16:0] slot_next_depth;
    reg        slot_hit;
    reg [23:0] slot_reward;
    reg [4:0]  slot_chain;
    reg        slot_free;
    reg [2:0]  selected_free_slot;

    wire pending_fatal_commit = scan_results_ready && scan_result_hit &&
                                (health == 1);

    always @(posedge clk) begin
        if (!resetn) begin
            state          <= `LS_STATE_TITLE;
            player_lane    <= 2'd1;
            jump_timer     <= 6'd0;
            health         <= 2'd3;
            invuln         <= 7'd0;
            hit_flash      <= 5'd0;
            action_flash   <= 5'd0;
            prompt_kind    <= `LS_PROMPT_LINK;
            prompt_slot    <= 3'b111;
            chain          <= 4'd0;
            chain_timer    <= 8'd0;
            score          <= 24'd0;
            high_score     <= 24'd0;
            run_frames     <= 16'd0;
            relay_count    <= 2'd0;
            sector_frame   <= 16'd0;
            scroll         <= 10'd0;
            curve          <= 6'sd0;
            spawn_clock    <= START_SPAWN;
            pattern_id     <= 4'd0;
            restart_pending<= 1'b0;
            scan_active        <= 1'b0;
            scan_index         <= 3'd0;
            scan_lane          <= 2'd1;
            scan_jump_timer    <= 6'd0;
            scan_invulnerable  <= 1'b0;
            scan_hit_accum     <= 1'b0;
            scan_reward_accum  <= 24'd0;
            scan_chain_accum   <= 5'd0;
            scan_free_slot     <= 3'b111;
            scan_spawn_request <= 1'b0;
            scan_post_pending  <= 1'b0;
            post_free_slot     <= 3'b111;
            scan_results_ready <= 1'b0;
            scan_result_hit    <= 1'b0;
            scan_result_reward <= 24'd0;
            scan_result_chain  <= 5'd0;
            project_kick       <= 1'b0;
            for (i = 0; i < ROWS; i = i + 1) begin
                row_valid[i]     <= 1'b0;
                row_depth_fp[i]  <= 17'd0;
                row_obstacle[i]  <= 3'd0;
                row_pickup[i]    <= 3'd0;
                row_kind[i]      <= `LS_KIND_BLOCK;
                row_switched[i]  <= 1'b0;
            end
        end else begin
            project_kick <= 1'b0;

            if (frame_tick) begin
                prompt_kind <= prompt_next_kind;
                prompt_slot <= prompt_next_slot;

                if (hit_flash != 0)
                    hit_flash <= hit_flash - 1'b1;
                if (action_flash != 0)
                    action_flash <= action_flash - 1'b1;

                // Commit only pre-registered scan results.  score sees one
                // adder and a hit/reward mux instead of six parallel rows.
                if (scan_results_ready) begin
                    scan_results_ready <= 1'b0;
                    if (scan_result_hit) begin
                        score       <= score + 24'd1;
                        chain       <= 4'd0;
                        chain_timer <= 8'd0;
                        hit_flash   <= 5'd14;
                        invuln      <= INVULN_FRAMES;
                        if (health == 1) begin
                            health <= 2'd0;
                            state  <= `LS_STATE_RESULT;
                        end else begin
                            health <= health - 1'b1;
                        end
                    end else begin
                        score <= score + scan_result_reward;
                        if (scan_result_chain != 0) begin
                            commit_chain_sum = {2'b00, chain} +
                                               {1'b0, scan_result_chain};
                            if (commit_chain_sum > 6'd15)
                                chain <= 4'd15;
                            else
                                chain <= commit_chain_sum[3:0];
                            chain_timer <= 8'd120;
                        end else if (chain_timer != 0) begin
                            chain_timer <= chain_timer - 1'b1;
                        end else begin
                            chain <= 4'd0;
                        end
                    end
                end

                case (state)
                `LS_STATE_TITLE: begin
                    scroll <= scroll + 10'd2;
                    if (action_press) begin
                        state          <= `LS_STATE_PLAY;
                        player_lane    <= 2'd1;
                        jump_timer     <= 6'd0;
                        health         <= 2'd3;
                        invuln         <= 7'd0;
                        hit_flash      <= 5'd0;
                        action_flash   <= 5'd0;
                        chain          <= 4'd0;
                        chain_timer    <= 8'd0;
                        score          <= 24'd0;
                        run_frames     <= 16'd0;
                        relay_count    <= 2'd0;
                        sector_frame   <= 16'd0;
                        scroll         <= 10'd0;
                        curve          <= 6'sd0;
                        spawn_clock    <= START_SPAWN;
                        pattern_id     <= 4'd0;
                        restart_pending    <= 1'b0;
                        scan_active        <= 1'b0;
                        scan_post_pending  <= 1'b0;
                        scan_results_ready <= 1'b0;
                        scan_spawn_request <= 1'b0;
                        for (i = 0; i < ROWS; i = i + 1) begin
                            row_valid[i]     <= 1'b0;
                            row_depth_fp[i]  <= 17'd0;
                            row_obstacle[i]  <= 3'd0;
                            row_pickup[i]    <= 3'd0;
                            row_kind[i]      <= `LS_KIND_BLOCK;
                            row_switched[i]  <= 1'b0;
                        end
                    end
                end

                `LS_STATE_RESULT: begin
                    scroll <= scroll + 10'd1;
                    if (score > high_score)
                        high_score <= score;
                    if (action_press)
                        restart_pending <= 1'b1;
                    // If the last PLAY scan is still waiting to commit, retain
                    // the restart request for one frame so its reward reaches
                    // both score and high_score before the new run is cleared.
                    if ((restart_pending || action_press) &&
                        !scan_results_ready && !scan_active &&
                        !scan_post_pending) begin
                        state          <= `LS_STATE_PLAY;
                        player_lane    <= 2'd1;
                        jump_timer     <= 6'd0;
                        health         <= 2'd3;
                        invuln         <= 7'd0;
                        hit_flash      <= 5'd0;
                        action_flash   <= 5'd0;
                        chain          <= 4'd0;
                        chain_timer    <= 8'd0;
                        score          <= 24'd0;
                        run_frames     <= 16'd0;
                        relay_count    <= 2'd0;
                        sector_frame   <= 16'd0;
                        scroll         <= 10'd0;
                        curve          <= 6'sd0;
                        spawn_clock    <= START_SPAWN;
                        pattern_id     <= 4'd0;
                        restart_pending    <= 1'b0;
                        scan_spawn_request <= 1'b0;
                        for (i = 0; i < ROWS; i = i + 1) begin
                            row_valid[i]     <= 1'b0;
                            row_depth_fp[i]  <= 17'd0;
                            row_obstacle[i]  <= 3'd0;
                            row_pickup[i]    <= 3'd0;
                            row_kind[i]      <= `LS_KIND_BLOCK;
                            row_switched[i]  <= 1'b0;
                        end
                    end
                end

                default: begin // LS_STATE_PLAY
                    restart_pending <= 1'b0;
                    // A fatal result belongs to the preceding scan.  Do not
                    // launch a speculative extra PLAY frame behind it.
                    if (!pending_fatal_commit) begin
                        run_frames <= run_frames + 1'b1;
                        scroll <= scroll + (DEPTH_STEP_FP >> 4);
                        case (run_frames[8:6])
                            3'd0: curve <=  6'sd0;
                            3'd1: curve <=  6'sd4;
                            3'd2: curve <=  6'sd8;
                            3'd3: curve <=  6'sd4;
                            3'd4: curve <=  6'sd0;
                            3'd5: curve <= -6'sd4;
                            3'd6: curve <= -6'sd8;
                            default: curve <= -6'sd4;
                        endcase

                        if (sector_frame == SECTOR_FRAMES - 1) begin
                            sector_frame <= 16'd0;
                            if (relay_count == SECTOR_COUNT - 1) begin
                                relay_count <= SECTOR_COUNT;
                                state <= `LS_STATE_RESULT;
                            end else begin
                                relay_count <= relay_count + 1'b1;
                            end
                        end else begin
                            sector_frame <= sector_frame + 1'b1;
                        end

                        if (jump_timer != 0)
                            jump_timer <= jump_timer - 1'b1;
                        if (invuln != 0)
                            invuln <= invuln - 1'b1;

                        lane_for_frame = player_lane;
                        if (left_press && !right_press && (player_lane != 0))
                            lane_for_frame = player_lane - 1'b1;
                        else if (right_press && !left_press && (player_lane != 2))
                            lane_for_frame = player_lane + 1'b1;
                        player_lane <= lane_for_frame;

                        frame_reward_seed = 24'd1;
                        frame_chain_seed = 5'd0;

                        // Context ACTION has strict priority over jump.  Its
                        // reward seeds the serial accumulator; score itself is
                        // untouched until the next frame boundary.
                        if (action_press) begin
                            if ((prompt_kind == `LS_PROMPT_SWITCH) &&
                                (prompt_slot < ROWS) &&
                                row_valid[prompt_slot] &&
                                (row_kind[prompt_slot] == `LS_KIND_SWITCH) &&
                                !row_switched[prompt_slot]) begin
                                row_obstacle[prompt_slot] <=
                                    {row_obstacle[prompt_slot][1:0],
                                     row_obstacle[prompt_slot][2]};
                                row_pickup[prompt_slot] <=
                                    {row_pickup[prompt_slot][1:0],
                                     row_pickup[prompt_slot][2]};
                                row_switched[prompt_slot] <= 1'b1;
                                action_flash <= 5'd12;
                                frame_reward_seed = 24'd31;
                                frame_chain_seed = 5'd2;
                            end else if (jump_timer == 0) begin
                                jump_timer <= JUMP_FRAMES;
                                action_flash <= 5'd5;
                            end
                        end

                        if (spawn_clock != 0) begin
                            spawn_clock <= spawn_clock - 1'b1;
                            scan_spawn_request <= 1'b0;
                        end else begin
                            scan_spawn_request <= 1'b1;
                        end

                        scan_active       <= 1'b1;
                        scan_index        <= 3'd0;
                        scan_lane         <= lane_for_frame;
                        scan_jump_timer   <= jump_timer;
                        scan_invulnerable <= (invuln != 0) ||
                                             (scan_results_ready &&
                                              scan_result_hit);
                        scan_hit_accum    <= 1'b0;
                        scan_reward_accum <= frame_reward_seed;
                        scan_chain_accum  <= frame_chain_seed;
                        scan_free_slot    <= 3'b111;
                    end
                end
                endcase
            end else if (scan_active) begin
                // Exactly one row is read, advanced, collided, and accumulated
                // per pixel clock.  Blocking temporaries describe only this
                // slot and never feed visible frame state directly.
                slot_next_depth = row_depth_fp[scan_index] + DEPTH_STEP_FP;
                slot_hit = 1'b0;
                slot_reward = 24'd0;
                slot_chain = 5'd0;
                slot_free = !row_valid[scan_index];

                if (row_valid[scan_index]) begin
                    row_depth_fp[scan_index] <= slot_next_depth;
                    if ((row_depth_fp[scan_index][15:8] < HIT_DEPTH) &&
                        (slot_next_depth[15:8] >= HIT_DEPTH)) begin
                        if (row_pickup[scan_index][scan_lane]) begin
                            row_pickup[scan_index][scan_lane] <= 1'b0;
                            if (row_kind[scan_index] == `LS_KIND_RELAY)
                                slot_reward = 24'd50;
                            else
                                slot_reward = 24'd10;
                            slot_chain = 5'd1;
                        end

                        if (row_obstacle[scan_index][scan_lane]) begin
                            if ((row_kind[scan_index] == `LS_KIND_JUMP) &&
                                (scan_jump_timer > JUMP_CLEAR_MIN)) begin
                                slot_reward = slot_reward + 24'd25;
                                slot_chain = slot_chain + 5'd2;
                            end else if (!scan_invulnerable) begin
                                slot_hit = 1'b1;
                            end
                        end
                    end

                    // Leave headroom so an eight-bit projected depth can
                    // never wrap to the horizon while row_valid is asserted.
                    if (slot_next_depth[16:8] >= 9'd248) begin
                        row_valid[scan_index] <= 1'b0;
                        slot_free = 1'b1;
                    end
                end

                selected_free_slot = scan_free_slot;
                if (slot_free && (selected_free_slot == 3'b111))
                    selected_free_slot = scan_index;

                if (scan_index == ROWS - 1) begin
                    scan_active        <= 1'b0;
                    scan_post_pending  <= 1'b1;
                    post_free_slot     <= selected_free_slot;
                    scan_results_ready <= 1'b1;
                    scan_result_hit    <= scan_hit_accum | slot_hit;
                    scan_result_reward <= scan_reward_accum + slot_reward;
                    scan_result_chain  <= scan_chain_accum + slot_chain;
                end else begin
                    scan_index        <= scan_index + 1'b1;
                    scan_hit_accum    <= scan_hit_accum | slot_hit;
                    scan_reward_accum <= scan_reward_accum + slot_reward;
                    scan_chain_accum  <= scan_chain_accum + slot_chain;
                    scan_free_slot    <= selected_free_slot;
                end
            end else if (scan_post_pending) begin
                // Spawning is a separate cycle so a slot that just despawned
                // on row 5 can safely be reused without another priority tree.
                if (scan_spawn_request && (post_free_slot != 3'b111)) begin
                    row_valid[post_free_slot]    <= 1'b1;
                    row_depth_fp[post_free_slot] <= 17'd0;
                    row_obstacle[post_free_slot] <= spawn_obstacle;
                    row_pickup[post_free_slot]   <= spawn_pickup;
                    row_kind[post_free_slot]     <= spawn_kind;
                    row_switched[post_free_slot] <= 1'b0;
                    pattern_id <= pattern_id + 1'b1;
                    spawn_clock <= SPAWN_INTERVAL;
                end
                scan_spawn_request <= 1'b0;
                scan_post_pending <= 1'b0;
                project_kick <= 1'b1;
            end
        end
    end

    // Projection is deliberately serialized over the six rows between game
    // frames.  Renderer-facing values remain stable until each conversion is
    // complete.
    reg [1:0] project_state;
    reg [2:0] project_index;
    reg       project_start;
    reg [7:0] project_depth;
    wire      project_busy;
    wire      project_done;
    wire [7:0] project_y;
    wire [7:0] project_spread;
    wire [3:0] project_scale;

    projection_engine u_projector (
        .clk(clk),
        .resetn(resetn),
        .start(project_start),
        .depth(project_depth),
        .busy(project_busy),
        .done(project_done),
        .screen_y(project_y),
        .lane_spread(project_spread),
        .scale(project_scale)
    );

    integer j;
    always @(posedge clk) begin
        if (!resetn) begin
            project_state <= 2'd0;
            project_index <= 3'd0;
            project_start <= 1'b0;
            project_depth <= 8'd0;
            for (j = 0; j < ROWS; j = j + 1) begin
                row_y[j]      <= `LS_HORIZON;
                row_spread[j] <= 8'd8;
                row_scale[j]  <= 4'd1;
            end
        end else begin
            project_start <= 1'b0;
            if (project_kick) begin
                project_index <= 3'd0;
                project_state <= 2'd1;
            end else begin
                case (project_state)
                    2'd1: begin
                        project_depth <= row_valid[project_index] ?
                                         row_depth_fp[project_index][15:8] : 8'd0;
                        project_start <= 1'b1;
                        project_state <= 2'd2;
                    end
                    2'd2: if (project_done) begin
                        row_y[project_index]      <= project_y;
                        row_spread[project_index] <= project_spread;
                        row_scale[project_index]  <= project_scale;
                        if (project_index == ROWS - 1) begin
                            project_state <= 2'd0;
                        end else begin
                            project_index <= project_index + 1'b1;
                            project_state <= 2'd1;
                        end
                    end
                    default: project_state <= 2'd0;
                endcase
            end
        end
    end
endmodule
