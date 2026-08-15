`timescale 1ns/1ps
`include "game/tetris_defs.vh"

// Compact, framebuffer-free Tetris rules engine.
//
// Controls are edge/pulse inputs.  Rotate+Drop is hard drop, and Left+Right
// toggles pause. On GAMEOVER, Rotate+Drop starts a fresh game. board_flat is a
// compatibility/debug output; the synthesizable renderer uses the narrow row
// read port instead of flattening the BSRAM-backed playfield.
module tetris_core #(
    parameter integer CLEAR_FRAMES = 20,
    parameter integer LOCK_DELAY_FRAMES = 30,
    parameter integer LOCK_RESET_LIMIT = 8
) (
    input  wire              clk,
    input  wire              reset_n,
    input  wire              frame_tick,
    input  wire              action_left,
    input  wire              action_right,
    input  wire              action_rotate,
    input  wire              action_drop,
    input  wire              action_hold,
    input  wire [3:0]        board_read_x,
    input  wire [4:0]        board_read_y,

    output wire [799:0]      board_flat,
    output wire [3:0]        board_read_data,
    output reg  [2:0]        current_piece,
    output reg  [1:0]        current_rot,
    output reg  signed [4:0] current_x,
    output reg  signed [5:0] current_y,
    output reg  signed [5:0] ghost_y,
    output reg  [2:0]        next_piece,
    output reg  [2:0]        hold_piece,
    output reg               hold_valid,
    output reg               hold_used,
    output reg               blitz_mode,
    output reg  [7:0]        time_seconds,
    output reg  [11:0]       time_bcd,
    output reg  [2:0]        state,
    output reg  [19:0]       clear_mask,
    output wire [2:0]        clear_phase,
    output reg  [22:0]       score,
    output reg  [22:0]       high_score,
    output reg  [9:0]        lines,
    output reg  [6:0]        level,
    output reg  [4:0]        combo,
    output reg               b2b,
    output reg  [27:0]       score_bcd,
    output reg  [27:0]       high_bcd,
    output reg  [11:0]       lines_bcd,
    output reg  [7:0]        level_bcd
);

    // Only occupancy is persistent. Two mirrored semi-dual-port BSRAMs provide
    // independent game/video reads on a GW1NSR-4C without true-dual-port RAM.
    wire [9:0] board_video_row;
    wire [9:0] board_game_row;
    reg  [4:0] board_game_addr;
    reg  [9:0] board_game_wdata;
    reg        board_game_we;
    reg        board_clear_active;
    reg  [4:0] board_clear_row;

    reg [13:0] bag_seed;
    reg [2:0] bag_pos;
    reg [15:0] rng_state;
    reg [13:0] random_bag_seed;
    reg [4:0] gravity_counter;
    reg [5:0] clear_timer;
    reg [5:0] second_divider;
    reg [2:0] spawn_piece;
    reg       spawn_advance_bag;
    reg       spawn_is_hold;

    // Ghost placement is found iteratively (one row/clock), avoiding a large
    // 20-deep combinational collision chain.  A hard drop is similarly a tiny
    // clock-rate pipeline, invisible at video frame rates.
    reg signed [5:0] ghost_work_y;
    reg              ghost_busy;
    reg              rotate_pending;
    reg [2:0]        rotate_try;
    reg              lock_active;
    reg [3:0]        lock_index;
    reg              grounded;
    reg [5:0]        lock_delay_counter;
    reg [3:0]        lock_reset_count;
    reg              ground_probe_pending;
    reg              lock_above_top;
    reg              line_scan_active;
    reg              line_scan_done;
    reg [4:0]        line_scan_row;
    reg [19:0]       line_scan_mask;
    reg [2:0]        line_scan_count;
    reg              compact_active;
    reg signed [5:0] compact_src;
    reg signed [5:0] compact_dst;
    reg              lock_phase;
    reg              line_scan_phase;
    reg              compact_phase;

    // One shared, iterative binary-to-BCD converter services all HUD values.
    // It replaces four wide combinational /10 and %10 networks; conversion
    // latency is at most a few microseconds and therefore invisible on screen.
    reg [22:0] bcd_source;
    reg [27:0] bcd_work;
    reg [4:0]  bcd_bit_count;
    reg [2:0]  bcd_target;
    reg        bcd_busy;
    reg [27:0] bcd_adjusted;
    integer bcd_digit;

    reg signed [2:0] kick_dx;
    reg signed [2:0] kick_dy;
    reg signed [5:0] lock_board_x;
    reg signed [5:0] lock_board_y;
    always @* begin
        kick_dx = 0;
        kick_dy = 0;
        case (rotate_try)
            3'd1: kick_dx = -1;
            3'd2: kick_dx = 1;
            3'd3: kick_dx = -2;
            3'd4: kick_dx = 2;
            3'd5: kick_dy = -1;
            default: begin kick_dx = 0; kick_dy = 0; end
        endcase
    end
    wire [15:0] current_mask = piece_mask(current_piece, current_rot);
    always @* begin
        lock_board_x = current_x;
        lock_board_y = current_y;
        lock_board_x = lock_board_x + {4'd0, lock_index[1:0]};
        lock_board_y = lock_board_y + {4'd0, lock_index[3:2]};
    end
    wire lock_cell_above_top = current_mask[lock_index] &&
                               (lock_board_y < 0);

    always @* begin
        bcd_adjusted = bcd_work;
        for (bcd_digit = 0; bcd_digit < 7; bcd_digit = bcd_digit + 1)
            if (bcd_adjusted[bcd_digit*4 +: 4] >= 5)
                bcd_adjusted[bcd_digit*4 +: 4] =
                    bcd_adjusted[bcd_digit*4 +: 4] + 3;
    end

    function [2:0] settled_palette;
        input [3:0] px;
        input [4:0] py;
        reg [2:0] hash;
        begin
            hash = px[2:0] ^ py[2:0] ^ {py[0], px[1:0]};
            settled_palette = (hash == 0) ? 3'd7 : hash;
        end
    endfunction

    assign board_flat = 800'd0;
    assign board_read_data = ((board_read_x < 10) && (board_read_y < 20) &&
                              board_video_row[board_read_x])
        ? {1'b0, settled_palette(board_read_x, board_read_y)}
        : 4'd0;

    tetris_board_ram u_board (
        .clk(clk),
        .video_addr(board_read_y),
        .video_row(board_video_row),
        .game_addr(board_game_addr),
        .game_wdata(board_game_wdata),
        .game_we(board_game_we),
        .game_row(board_game_row)
    );

    // 4x4 masks, bit (py*4+px).  The small fixed masks synthesize much more
    // cleanly than storing/rotating bitmap memories.
    function [15:0] piece_mask;
        input [2:0] p;
        input [1:0] r;
        begin
            case (p)
                `TET_I: case (r)
                    2'd0: piece_mask = 16'h00f0;
                    2'd1: piece_mask = 16'h4444;
                    2'd2: piece_mask = 16'h0f00;
                    default: piece_mask = 16'h2222;
                endcase
                `TET_J: case (r)
                    2'd0: piece_mask = 16'h0071;
                    2'd1: piece_mask = 16'h0226;
                    2'd2: piece_mask = 16'h0470;
                    default: piece_mask = 16'h0322;
                endcase
                `TET_L: case (r)
                    2'd0: piece_mask = 16'h0074;
                    2'd1: piece_mask = 16'h0622;
                    2'd2: piece_mask = 16'h0170;
                    default: piece_mask = 16'h0223;
                endcase
                `TET_O: piece_mask = 16'h0066;
                `TET_S: case (r)
                    2'd0: piece_mask = 16'h0036;
                    2'd1: piece_mask = 16'h0462;
                    2'd2: piece_mask = 16'h0360;
                    default: piece_mask = 16'h0231;
                endcase
                `TET_T: case (r)
                    2'd0: piece_mask = 16'h0072;
                    2'd1: piece_mask = 16'h0262;
                    2'd2: piece_mask = 16'h0270;
                    default: piece_mask = 16'h0232;
                endcase
                default: case (r) // Z
                    2'd0: piece_mask = 16'h0063;
                    2'd1: piece_mask = 16'h0264;
                    2'd2: piece_mask = 16'h0630;
                    default: piece_mask = 16'h0132;
                endcase
            endcase
        end
    endfunction

    // Compact Fisher-Yates code. The seed stores j6..j1, where each ji is the
    // random index swapped with slot i. Reversing those six swaps maps a final
    // position back to its original piece ID. Every one of 7! permutations is
    // representable without storing a seven-entry shuffle network.
    function [2:0] bag_piece;
        input [13:0] seed;
        input [2:0] pos;
        reg [2:0] source;
        reg [2:0] swap_index;
        begin
            source = pos;
            swap_index = {2'd0, seed[0]};
            if (source == 3'd1) source = swap_index;
            else if (source == swap_index) source = 3'd1;
            swap_index = {1'd0, seed[2:1]};
            if (source == 3'd2) source = swap_index;
            else if (source == swap_index) source = 3'd2;
            swap_index = {1'd0, seed[4:3]};
            if (source == 3'd3) source = swap_index;
            else if (source == swap_index) source = 3'd3;
            swap_index = seed[7:5];
            if (source == 3'd4) source = swap_index;
            else if (source == swap_index) source = 3'd4;
            swap_index = seed[10:8];
            if (source == 3'd5) source = swap_index;
            else if (source == swap_index) source = 3'd5;
            swap_index = seed[13:11];
            if (source == 3'd6) source = swap_index;
            else if (source == swap_index) source = 3'd6;
            bag_piece = source;
        end
    endfunction

    // The free-running maximal-length LFSR continuously offers a new shuffle
    // code. Invalid Fisher-Yates indices are rejected in the background, so
    // all accepted codes are fair bags. START and bag boundaries sample the
    // latest code; human button timing makes repeated games start differently.
    wire rng_feedback = rng_state[15] ^ rng_state[13] ^
                        rng_state[12] ^ rng_state[10];
    wire bag_candidate_valid = (rng_state[13:11] <= 3'd6) &&
                               (rng_state[10:8] <= 3'd5) &&
                               (rng_state[7:5] <= 3'd4) &&
                               (rng_state[2:1] <= 2'd2);
    always @(posedge clk) begin
        if (!reset_n) begin
            rng_state <= 16'h0001;
            random_bag_seed <= 14'h0123;
        end else begin
            rng_state <= {rng_state[14:0], rng_feedback};
            if (bag_candidate_valid)
                random_bag_seed <= rng_state[13:0];
        end
    end

    function [4:0] gravity_period;
        input [6:0] lvl;
        begin
            if (lvl >= 7'd14)
                gravity_period = 5'd2;
            else
                gravity_period = 5'd30 - {lvl[3:0], 1'b0};
        end
    endfunction

    localparam [3:0] COLL_NONE   = 4'd0;
    localparam [3:0] COLL_GHOST  = 4'd1;
    localparam [3:0] COLL_ROTATE = 4'd2;
    localparam [3:0] COLL_LEFT   = 4'd3;
    localparam [3:0] COLL_RIGHT  = 4'd4;
    localparam [3:0] COLL_SOFT   = 4'd5;
    localparam [3:0] COLL_GRAV   = 4'd6;
    localparam [3:0] COLL_HARD   = 4'd7;
    localparam [3:0] COLL_SPAWN  = 4'd8;
    localparam [3:0] COLL_GROUND = 4'd9;
    localparam [5:0] LOCK_DELAY_TICKS = LOCK_DELAY_FRAMES;
    localparam [3:0] LOCK_RESET_MAX = LOCK_RESET_LIMIT;

    reg [3:0] collision_request_owner;
    reg signed [5:0] collision_request_x;
    reg signed [5:0] collision_request_y;
    reg [2:0] collision_request_piece;
    reg [1:0] collision_request_rot;

    reg collision_busy;
    reg collision_done;
    reg collision_done_hit;
    reg [3:0] collision_active_owner;
    reg [3:0] collision_done_owner;
    reg signed [5:0] collision_active_x;
    reg signed [5:0] collision_active_y;
    reg [2:0] collision_active_piece;
    reg [1:0] collision_active_rot;
    reg [3:0] collision_index;
    reg collision_phase;
    reg collision_accum_hit;
    reg signed [5:0] collision_cell_x;
    reg signed [5:0] collision_cell_y;
    reg collision_cell_hit;
    wire [15:0] collision_scan_mask =
        piece_mask(collision_active_piece, collision_active_rot);
    wire action_any = action_left | action_right | action_rotate | action_drop | action_hold;
    wire lock_delay_expiring = grounded && frame_tick &&
                               (lock_delay_counter + 1'b1 >= LOCK_DELAY_TICKS);

    // Requests latch the complete candidate, so one-cycle button pulses remain
    // safe while the scanner checks one of the sixteen mask cells per clock.
    always @* begin
        collision_request_owner = COLL_NONE;
        collision_request_x = current_x;
        collision_request_y = current_y;
        collision_request_piece = current_piece;
        collision_request_rot = current_rot;
        if (!board_clear_active && !lock_delay_expiring &&
            ((!collision_busy && !collision_done) ||
            (collision_busy && (collision_active_owner == COLL_GHOST) && action_any))
        )
        case (state)
            `TET_STATE_PLAY: begin
                if (action_left && action_right) begin
                    collision_request_owner = COLL_NONE;
                end else if (action_rotate && action_drop) begin
                    collision_request_owner = COLL_NONE;
                end else if (action_hold) begin
                    collision_request_owner = COLL_NONE;
                end else if (ground_probe_pending) begin
                    collision_request_owner = COLL_GROUND;
                    collision_request_y = current_y + 6'sd1;
                end else if (rotate_pending) begin
                    collision_request_owner = COLL_ROTATE;
                    collision_request_x = current_x + kick_dx;
                    collision_request_y = current_y + kick_dy;
                    collision_request_rot = current_rot + 1'b1;
                end else if (action_rotate) begin
                    collision_request_owner = COLL_NONE;
                end else if (action_left) begin
                    collision_request_owner = COLL_LEFT;
                    collision_request_x = current_x - 6'sd1;
                end else if (action_right) begin
                    collision_request_owner = COLL_RIGHT;
                    collision_request_x = current_x + 6'sd1;
                end else if (action_drop) begin
                    collision_request_owner = COLL_SOFT;
                    collision_request_y = current_y + 6'sd1;
                end else if (frame_tick &&
                             (gravity_counter + 1'b1 >= gravity_period(level))) begin
                    collision_request_owner = COLL_GRAV;
                    collision_request_y = current_y + 6'sd1;
                end else if (ghost_busy) begin
                    collision_request_owner = COLL_GHOST;
                    collision_request_y = ghost_work_y + 6'sd1;
                end
            end
            `TET_STATE_HARD_DROP: begin
                collision_request_owner = COLL_HARD;
                collision_request_y = current_y + 6'sd1;
            end
            `TET_STATE_SPAWN: begin
                collision_request_owner = COLL_SPAWN;
                collision_request_x = 6'sd3;
                collision_request_y = 6'sd0;
                collision_request_piece = spawn_piece;
                collision_request_rot = 2'd0;
            end
            default: collision_request_owner = COLL_NONE;
        endcase
    end

    always @* begin
        collision_cell_x = collision_active_x;
        collision_cell_y = collision_active_y;
        collision_cell_x = collision_cell_x + {4'd0, collision_index[1:0]};
        collision_cell_y = collision_cell_y + {4'd0, collision_index[3:2]};
        collision_cell_hit = 1'b0;
        if (collision_scan_mask[collision_index]) begin
            if ((collision_cell_x < 0) || (collision_cell_x >= 10) ||
                (collision_cell_y >= 20))
                collision_cell_hit = 1'b1;
            else if ((collision_cell_y >= 0) &&
                     board_game_row[collision_cell_x])
                collision_cell_hit = 1'b1;
        end
    end

    always @(posedge clk) begin
        if (!reset_n) begin
            collision_busy <= 1'b0;
            collision_done <= 1'b0;
            collision_done_hit <= 1'b0;
            collision_active_owner <= COLL_NONE;
            collision_done_owner <= COLL_NONE;
            collision_active_x <= 6'sd0;
            collision_active_y <= 6'sd0;
            collision_active_piece <= `TET_I;
            collision_active_rot <= 2'd0;
            collision_index <= 4'd0;
            collision_phase <= 1'b0;
            collision_accum_hit <= 1'b0;
        end else begin
            collision_done <= 1'b0;
            if (board_clear_active) begin
                collision_busy <= 1'b0;
                collision_phase <= 1'b0;
                collision_accum_hit <= 1'b0;
            end else if (collision_busy && (collision_active_owner == COLL_GHOST) && action_any) begin
                // User input preempts the background ghost scan.  Movement
                // requests replace it immediately; chords/rotate setup cancel
                // it and are handled by the gameplay FSM on this same edge.
                collision_busy <= (collision_request_owner != COLL_NONE);
                collision_active_owner <= collision_request_owner;
                collision_active_x <= collision_request_x;
                collision_active_y <= collision_request_y;
                collision_active_piece <= collision_request_piece;
                collision_active_rot <= collision_request_rot;
                collision_index <= 4'd0;
                collision_phase <= 1'b0;
                collision_accum_hit <= 1'b0;
            end else if (!collision_busy && (collision_request_owner != COLL_NONE)) begin
                collision_busy <= 1'b1;
                collision_active_owner <= collision_request_owner;
                collision_active_x <= collision_request_x;
                collision_active_y <= collision_request_y;
                collision_active_piece <= collision_request_piece;
                collision_active_rot <= collision_request_rot;
                collision_index <= 4'd0;
                collision_phase <= 1'b0;
                collision_accum_hit <= 1'b0;
            end else if (collision_busy) begin
                if (!collision_phase) begin
                    // Address is held for one clock so the synchronous game
                    // port presents this row before evaluating the cell.
                    collision_phase <= 1'b1;
                end else begin
                    collision_phase <= 1'b0;
                    if (collision_cell_hit || (collision_index == 15)) begin
                        collision_busy <= 1'b0;
                        collision_done <= 1'b1;
                        collision_done_owner <= collision_active_owner;
                        collision_done_hit <= collision_accum_hit | collision_cell_hit;
                    end else begin
                        collision_index <= collision_index + 1'b1;
                        collision_accum_hit <= collision_accum_hit | collision_cell_hit;
                    end
                end
            end
        end
    end

    wire line_scan_row_full = &board_game_row;

    // The game-side mirrored BSRAM read port is shared by the sequential FSM.
    always @* begin
        board_game_addr = 5'd0;
        board_game_wdata = 10'd0;
        board_game_we = 1'b0;
        if (board_clear_active) begin
            board_game_addr = board_clear_row;
            board_game_we = 1'b1;
        end else if (collision_busy) begin
            board_game_addr = ((collision_cell_y >= 0) &&
                               (collision_cell_y < 20))
                ? collision_cell_y[4:0] : 5'd0;
        end else if (state == `TET_STATE_LOCK_SCAN) begin
            if (lock_active) begin
                board_game_addr = ((lock_board_y >= 0) && (lock_board_y < 20))
                    ? lock_board_y[4:0] : 5'd0;
                if (lock_phase && current_mask[lock_index] &&
                    (lock_board_y >= 0) && (lock_board_y < 20) &&
                    (lock_board_x >= 0) && (lock_board_x < 10)) begin
                    board_game_we = 1'b1;
                    board_game_wdata = board_game_row |
                                       (10'b1 << lock_board_x);
                end
            end else if (line_scan_active) begin
                board_game_addr = line_scan_row;
            end
        end else if ((state == `TET_STATE_CLEAR) && compact_active) begin
            if (compact_src >= 0) begin
                board_game_addr = compact_phase ? compact_dst[4:0]
                                                : compact_src[4:0];
                if (compact_phase && !clear_mask[compact_src]) begin
                    board_game_we = 1'b1;
                    board_game_wdata = board_game_row;
                end
            end else if (compact_dst >= 0) begin
                board_game_addr = compact_dst[4:0];
                board_game_we = 1'b1;
                board_game_wdata = 10'd0;
            end
        end
    end

    reg [22:0] clear_award;
    reg [22:0] clear_award_latched;
    reg [10:0] clear_base;
    wire [2:0] award_line_count =
        (line_scan_active && (line_scan_row == 5'd19) && line_scan_row_full)
            ? line_scan_count + 1'b1 : line_scan_count;
    always @* begin
        case (award_line_count)
            3'd1: clear_base = 11'd100;
            3'd2: clear_base = 11'd300;
            3'd3: clear_base = 11'd500;
            3'd4: clear_base = 11'd800;
            default: clear_base = 11'd0;
        endcase
        clear_award = clear_base * (level + 1'b1);
        if ((award_line_count == 3'd4) && b2b)
            clear_award = clear_award + ((clear_base * (level + 1'b1)) >> 1);
        if ((award_line_count != 0) && (combo != 0))
            clear_award = clear_award + (23'd50 * combo * (level + 1'b1));
    end

    assign clear_phase = clear_timer[4:2];
    wire blitz_active = (state == `TET_STATE_PLAY) ||
                        (state == `TET_STATE_HARD_DROP) ||
                        (state == `TET_STATE_LOCK_SCAN) ||
                        (state == `TET_STATE_CLEAR) ||
                        (state == `TET_STATE_SPAWN);
    wire blitz_expire_now = blitz_mode && blitz_active && frame_tick &&
                            (second_divider == 6'd59) &&
                            (time_seconds == 8'd1);

    always @(posedge clk) begin
        if (!reset_n) begin
            state           <= `TET_STATE_ATTRACT;
            current_piece   <= `TET_I;
            current_rot     <= 2'd0;
            current_x       <= 5'sd3;
            current_y       <= 6'sd0;
            ghost_y         <= 6'sd0;
            next_piece      <= `TET_J;
            hold_piece      <= `TET_I;
            hold_valid      <= 1'b0;
            hold_used       <= 1'b0;
            blitz_mode      <= 1'b0;
            time_seconds    <= 8'd120;
            time_bcd        <= 12'h120;
            clear_mask      <= 20'd0;
            score           <= 23'd0;
            high_score      <= 23'd0;
            lines           <= 10'd0;
            level           <= 7'd0;
            combo           <= 5'd0;
            b2b             <= 1'b0;
            bag_seed        <= 14'd0;
            bag_pos         <= 3'd2;
            gravity_counter <= 5'd0;
            grounded        <= 1'b0;
            lock_delay_counter <= 6'd0;
            lock_reset_count <= 4'd0;
            ground_probe_pending <= 1'b0;
            lock_above_top  <= 1'b0;
            clear_timer     <= 6'd0;
            second_divider  <= 6'd0;
            spawn_piece     <= `TET_I;
            spawn_advance_bag <= 1'b1;
            spawn_is_hold   <= 1'b0;
            ghost_work_y    <= 6'sd0;
            ghost_busy      <= 1'b0;
            rotate_pending  <= 1'b0;
            rotate_try      <= 3'd0;
            lock_active     <= 1'b0;
            lock_index      <= 4'd0;
            lock_phase      <= 1'b0;
            line_scan_active <= 1'b0;
            line_scan_done  <= 1'b0;
            line_scan_phase <= 1'b0;
            line_scan_row   <= 5'd0;
            line_scan_mask  <= 20'd0;
            line_scan_count <= 3'd0;
            clear_award_latched <= 23'd0;
            compact_active  <= 1'b0;
            compact_phase   <= 1'b0;
            compact_src     <= 6'sd19;
            compact_dst     <= 6'sd19;
            board_clear_active <= 1'b0;
            board_clear_row <= 5'd0;
            score_bcd       <= 28'd0;
            high_bcd        <= 28'd0;
            lines_bcd       <= 12'd0;
            level_bcd       <= 8'd0;
            bcd_source      <= 23'd0;
            bcd_work        <= 28'd0;
            bcd_bit_count   <= 5'd0;
            bcd_target      <= 3'd0;
            bcd_busy        <= 1'b0;
        end else begin
            // High score is persistent across a restart and follows ordinary
            // drop points as well as line-clear awards.
            if (score > high_score)
                high_score <= score;

            // Shared 23-step double-dabble converter. It continuously services
            // SCORE/HIGH/LINES/LEVEL/TIME in round-robin order; a complete HUD
            // refresh takes only a few microseconds at the pixel clock.
            if (bcd_busy) begin
                bcd_work   <= {bcd_adjusted[26:0], bcd_source[22]};
                bcd_source <= {bcd_source[21:0], 1'b0};
                if (bcd_bit_count == 22) begin
                    case (bcd_target)
                        3'd0: score_bcd <= {bcd_adjusted[26:0], bcd_source[22]};
                        3'd1: high_bcd  <= {bcd_adjusted[26:0], bcd_source[22]};
                        3'd2: lines_bcd <= {bcd_adjusted[10:0], bcd_source[22]};
                        3'd3: level_bcd <= {bcd_adjusted[6:0], bcd_source[22]};
                        default: time_bcd <= {bcd_adjusted[10:0], bcd_source[22]};
                    endcase
                    bcd_busy <= 1'b0;
                    bcd_target <= (bcd_target == 3'd4)
                        ? 3'd0 : bcd_target + 1'b1;
                end else begin
                    bcd_bit_count <= bcd_bit_count + 1'b1;
                end
            end else begin
                case (bcd_target)
                    3'd0: bcd_source <= score;
                    3'd1: bcd_source <= high_score;
                    3'd2: bcd_source <= {13'd0, lines};
                    3'd3: bcd_source <= {16'd0, level};
                    default: bcd_source <= {15'd0, time_seconds};
                endcase
                bcd_work <= 28'd0;
                bcd_bit_count <= 5'd0;
                bcd_busy <= 1'b1;
            end

            if (blitz_mode && blitz_active && frame_tick) begin
                if (second_divider == 6'd59) begin
                    second_divider <= 6'd0;
                    if (time_seconds != 0)
                        time_seconds <= time_seconds - 1'b1;
                end else begin
                    second_divider <= second_divider + 1'b1;
                end
            end

            if (board_clear_active) begin
                if (board_clear_row == 5'd19) begin
                    board_clear_active <= 1'b0;
                    board_clear_row <= 5'd0;
                    state <= `TET_STATE_PLAY;
                    ghost_busy <= 1'b1;
                end else begin
                    board_clear_row <= board_clear_row + 1'b1;
                end
            end else if (blitz_expire_now) begin
                state <= `TET_STATE_GAMEOVER;
                ghost_busy <= 1'b0;
                rotate_pending <= 1'b0;
                lock_active <= 1'b0;
                grounded <= 1'b0;
                lock_delay_counter <= 6'd0;
                ground_probe_pending <= 1'b0;
                line_scan_active <= 1'b0;
                compact_active <= 1'b0;
            end else case (state)
                `TET_STATE_ATTRACT: begin
                    if (action_hold) begin
                        blitz_mode <= ~blitz_mode;
                    end else if (action_left) begin
                        blitz_mode <= 1'b0;
                    end else if (action_right) begin
                        blitz_mode <= 1'b1;
                    end else if (action_rotate || action_drop) begin
                        current_piece   <= bag_piece(random_bag_seed, 3'd0);
                        next_piece      <= bag_piece(random_bag_seed, 3'd1);
                        bag_seed        <= random_bag_seed;
                        bag_pos         <= 3'd2;
                        current_rot     <= 2'd0;
                        current_x       <= 5'sd3;
                        current_y       <= 6'sd0;
                        ghost_y         <= 6'sd0;
                        ghost_work_y    <= 6'sd0;
                        ghost_busy      <= 1'b0;
                        rotate_pending  <= 1'b0;
                        lock_active     <= 1'b0;
                        lock_phase      <= 1'b0;
                        grounded        <= 1'b0;
                        lock_delay_counter <= 6'd0;
                        lock_reset_count <= 4'd0;
                        ground_probe_pending <= 1'b0;
                        lock_above_top  <= 1'b0;
                        line_scan_active <= 1'b0;
                        line_scan_done  <= 1'b0;
                        line_scan_phase <= 1'b0;
                        compact_active  <= 1'b0;
                        compact_phase   <= 1'b0;
                        score           <= 23'd0;
                        lines           <= 10'd0;
                        level           <= 7'd0;
                        combo           <= 5'd0;
                        b2b             <= 1'b0;
                        hold_piece      <= `TET_I;
                        hold_valid      <= 1'b0;
                        hold_used       <= 1'b0;
                        time_seconds    <= 8'd120;
                        second_divider  <= 6'd0;
                        spawn_piece     <= bag_piece(random_bag_seed, 3'd0);
                        spawn_advance_bag <= 1'b1;
                        spawn_is_hold   <= 1'b0;
                        clear_mask      <= 20'd0;
                        gravity_counter <= 5'd0;
                        board_clear_active <= 1'b1;
                        board_clear_row <= 5'd0;
                        state           <= `TET_STATE_SPAWN;
                    end
                end

                `TET_STATE_PLAY: begin
                    if (collision_done) begin
                        case (collision_done_owner)
                            COLL_GHOST: begin
                                if (!collision_done_hit) begin
                                    ghost_work_y <= ghost_work_y + 1'b1;
                                    ghost_y <= ghost_work_y + 1'b1;
                                end else begin
                                    ghost_busy <= 1'b0;
                                end
                            end
                            COLL_ROTATE: begin
                                if (!collision_done_hit) begin
                                    current_x <= current_x + kick_dx;
                                    current_y <= current_y + kick_dy;
                                    current_rot <= current_rot + 1'b1;
                                    ghost_y <= current_y + kick_dy;
                                    ghost_work_y <= current_y + kick_dy;
                                    ghost_busy <= 1'b1;
                                    rotate_pending <= 1'b0;
                                    if (grounded) begin
                                        ground_probe_pending <= 1'b1;
                                        grounded <= 1'b0;
                                        if (lock_reset_count < LOCK_RESET_MAX) begin
                                            lock_delay_counter <= 6'd0;
                                            lock_reset_count <= lock_reset_count + 1'b1;
                                        end
                                    end
                                end else if (rotate_try == 5) begin
                                    rotate_pending <= 1'b0;
                                end else begin
                                    rotate_try <= rotate_try + 1'b1;
                                end
                            end
                            COLL_LEFT: if (!collision_done_hit) begin
                            current_x <= current_x - 1'b1;
                            ghost_y <= current_y;
                            ghost_work_y <= current_y;
                            ghost_busy <= 1'b1;
                            if (grounded) begin
                                ground_probe_pending <= 1'b1;
                                grounded <= 1'b0;
                                if (lock_reset_count < LOCK_RESET_MAX) begin
                                    lock_delay_counter <= 6'd0;
                                    lock_reset_count <= lock_reset_count + 1'b1;
                                end
                            end
                            end
                            COLL_RIGHT: if (!collision_done_hit) begin
                            current_x <= current_x + 1'b1;
                            ghost_y <= current_y;
                            ghost_work_y <= current_y;
                            ghost_busy <= 1'b1;
                            if (grounded) begin
                                ground_probe_pending <= 1'b1;
                                grounded <= 1'b0;
                                if (lock_reset_count < LOCK_RESET_MAX) begin
                                    lock_delay_counter <= 6'd0;
                                    lock_reset_count <= lock_reset_count + 1'b1;
                                end
                            end
                            end
                            COLL_GROUND: begin
                                ground_probe_pending <= 1'b0;
                                grounded <= collision_done_hit;
                                if (!collision_done_hit)
                                    lock_delay_counter <= 6'd0;
                            end
                            COLL_SOFT: begin
                                if (!collision_done_hit) begin
                                    current_y <= current_y + 1'b1;
                                    score <= score + 1'b1;
                                    ghost_y <= current_y + 1'b1;
                                    ghost_work_y <= current_y + 1'b1;
                                    ghost_busy <= 1'b1;
                                    grounded <= 1'b0;
                                    lock_delay_counter <= 6'd0;
                                end else begin
                                    grounded <= 1'b1;
                                    ghost_busy <= 1'b0;
                                end
                            end
                            COLL_GRAV: begin
                                if (!collision_done_hit) begin
                                current_y <= current_y + 1'b1;
                                grounded <= 1'b0;
                                lock_delay_counter <= 6'd0;
                                end else begin
                                    grounded <= 1'b1;
                                    ghost_busy <= 1'b0;
                                end
                            end
                            default: begin end
                        endcase
                    end else if (lock_delay_expiring && !collision_busy) begin
                        state <= `TET_STATE_LOCK_SCAN;
                        lock_active <= 1'b1;
                        lock_index <= 4'd0;
                        lock_phase <= 1'b0;
                        lock_above_top <= 1'b0;
                        grounded <= 1'b0;
                        ground_probe_pending <= 1'b0;
                        ghost_busy <= 1'b0;
                    end else if (!collision_busy ||
                                 ((collision_active_owner == COLL_GHOST) && action_any)) begin
                        // Chords and rotate setup do not need a collision scan.
                        if (action_left && action_right) begin
                            state <= `TET_STATE_PAUSE;
                            rotate_pending <= 1'b0;
                        end else if (action_rotate && action_drop) begin
                            state <= `TET_STATE_HARD_DROP;
                            grounded <= 1'b0;
                            lock_delay_counter <= 6'd0;
                            ground_probe_pending <= 1'b0;
                            ghost_busy <= 1'b0;
                            rotate_pending <= 1'b0;
                        end else if (action_hold && !hold_used) begin
                            hold_piece <= current_piece;
                            hold_valid <= 1'b1;
                            hold_used <= 1'b1;
                            spawn_piece <= hold_valid ? hold_piece : next_piece;
                            spawn_advance_bag <= !hold_valid;
                            spawn_is_hold <= 1'b1;
                            state <= `TET_STATE_SPAWN;
                            grounded <= 1'b0;
                            lock_delay_counter <= 6'd0;
                            ground_probe_pending <= 1'b0;
                            ghost_busy <= 1'b0;
                            rotate_pending <= 1'b0;
                        end else if (action_rotate && !rotate_pending) begin
                            rotate_try <= 3'd0;
                            rotate_pending <= 1'b1;
                        end
                        if (frame_tick &&
                            (gravity_counter + 1'b1 < gravity_period(level)))
                            gravity_counter <= gravity_counter + 1'b1;
                        else if (frame_tick)
                            gravity_counter <= 5'd0;
                        if (frame_tick && grounded && !lock_delay_expiring)
                            lock_delay_counter <= lock_delay_counter + 1'b1;
                    end
                end

                `TET_STATE_HARD_DROP: begin
                    if (collision_done && (collision_done_owner == COLL_HARD)) begin
                        if (!collision_done_hit) begin
                            current_y <= current_y + 1'b1;
                            score <= score + 2;
                        end else begin
                            state <= `TET_STATE_LOCK_SCAN;
                            lock_active <= 1'b1;
                            lock_index <= 4'd0;
                            lock_phase <= 1'b0;
                            lock_above_top <= 1'b0;
                            grounded <= 1'b0;
                            lock_delay_counter <= 6'd0;
                            ground_probe_pending <= 1'b0;
                        end
                    end
                end

                `TET_STATE_LOCK_SCAN: begin
                    if (lock_active) begin
                        if (lock_cell_above_top)
                            lock_above_top <= 1'b1;
                        if (lock_phase) begin
                            lock_phase <= 1'b0;
                            if (lock_index == 15) begin
                                lock_active <= 1'b0;
                                if (lock_above_top) begin
                                    state <= `TET_STATE_GAMEOVER;
                                    ghost_busy <= 1'b0;
                                end else begin
                                    line_scan_active <= 1'b1;
                                    line_scan_done <= 1'b0;
                                    line_scan_phase <= 1'b0;
                                    line_scan_row <= 5'd0;
                                    line_scan_mask <= 20'd0;
                                    line_scan_count <= 3'd0;
                                end
                            end else begin
                                lock_index <= lock_index + 1'b1;
                            end
                        end else if (current_mask[lock_index] &&
                                     (lock_board_y >= 0) && (lock_board_y < 20) &&
                                     (lock_board_x >= 0) && (lock_board_x < 10)) begin
                            lock_phase <= 1'b1;
                        end else if (lock_index == 15) begin
                            lock_active <= 1'b0;
                            if (lock_above_top || lock_cell_above_top) begin
                                state <= `TET_STATE_GAMEOVER;
                                ghost_busy <= 1'b0;
                            end else begin
                                line_scan_active <= 1'b1;
                                line_scan_done <= 1'b0;
                                line_scan_phase <= 1'b0;
                                line_scan_row <= 5'd0;
                                line_scan_mask <= 20'd0;
                                line_scan_count <= 3'd0;
                            end
                        end else begin
                            lock_index <= lock_index + 1'b1;
                        end
                    end else if (line_scan_active) begin
                        if (!line_scan_phase) begin
                            line_scan_phase <= 1'b1;
                        end else begin
                            line_scan_phase <= 1'b0;
                            line_scan_mask <= {line_scan_row_full,
                                               line_scan_mask[19:1]};
                            if (line_scan_row_full)
                                line_scan_count <= line_scan_count + 1'b1;
                            if (line_scan_row == 19) begin
                                line_scan_active <= 1'b0;
                                line_scan_done <= 1'b1;
                                clear_award_latched <= clear_award;
                            end else begin
                                line_scan_row <= line_scan_row + 1'b1;
                            end
                        end
                    end else if (line_scan_done && (line_scan_count != 0)) begin
                        line_scan_done <= 1'b0;
                        clear_mask  <= line_scan_mask;
                        clear_timer <= CLEAR_FRAMES;
                        score       <= score + clear_award_latched;
                        lines <= lines + line_scan_count;
                        if ((level < 7'd99) &&
                            ((lines + line_scan_count) >=
                             ((level + 1'b1) * 10)))
                            level <= level + 1'b1;
                        if (combo != 5'd31)
                            combo <= combo + 1'b1;
                        if (line_scan_count == 4)
                            b2b <= 1'b1;
                        else
                            b2b <= 1'b0;
                        state <= `TET_STATE_CLEAR;
                    end else if (line_scan_done) begin
                        line_scan_done <= 1'b0;
                        combo <= 5'd0;
                        clear_mask <= 20'd0;
                        spawn_piece <= next_piece;
                        spawn_advance_bag <= 1'b1;
                        spawn_is_hold <= 1'b0;
                        state <= `TET_STATE_SPAWN;
                    end
                end

                `TET_STATE_CLEAR: begin
                    if (compact_active) begin
                        if (compact_src >= 0) begin
                            if (!compact_phase) begin
                                compact_phase <= 1'b1;
                            end else begin
                                compact_phase <= 1'b0;
                                if (!clear_mask[compact_src])
                                    compact_dst <= compact_dst - 1'b1;
                                compact_src <= compact_src - 1'b1;
                            end
                        end else if (compact_dst >= 0) begin
                            compact_dst <= compact_dst - 1'b1;
                        end else begin
                            compact_active <= 1'b0;
                            compact_phase <= 1'b0;
                            clear_mask <= 20'd0;
                            spawn_piece <= next_piece;
                            spawn_advance_bag <= 1'b1;
                            spawn_is_hold <= 1'b0;
                            state <= `TET_STATE_SPAWN;
                        end
                    end else if (frame_tick) begin
                        if (clear_timer > 1) begin
                            clear_timer <= clear_timer - 1'b1;
                        end else begin
                            clear_timer <= 6'd0;
                            compact_active <= 1'b1;
                            compact_phase <= 1'b0;
                            compact_src <= 6'sd19;
                            compact_dst <= 6'sd19;
                        end
                    end
                end

                `TET_STATE_SPAWN: begin
                    if (collision_done && (collision_done_owner == COLL_SPAWN)) begin
                        current_piece <= spawn_piece;
                        current_rot   <= 2'd0;
                        current_x     <= 5'sd3;
                        current_y     <= 6'sd0;
                        ghost_y       <= 6'sd0;
                        ghost_work_y  <= 6'sd0;
                        gravity_counter <= 5'd0;
                        grounded <= 1'b0;
                        lock_delay_counter <= 6'd0;
                        lock_reset_count <= 4'd0;
                        ground_probe_pending <= 1'b0;
                        lock_above_top <= 1'b0;
                        rotate_pending <= 1'b0;
                        lock_active <= 1'b0;
                        lock_phase <= 1'b0;
                        line_scan_active <= 1'b0;
                        line_scan_done <= 1'b0;
                        line_scan_phase <= 1'b0;
                        if (spawn_advance_bag) begin
                            if (bag_pos < 3'd7) begin
                                next_piece <= bag_piece(bag_seed, bag_pos);
                                bag_pos <= bag_pos + 1'b1;
                            end else begin
                                bag_seed <= random_bag_seed;
                                next_piece <= bag_piece(random_bag_seed, 3'd0);
                                bag_pos <= 3'd1;
                            end
                        end
                        if (collision_done_hit) begin
                            state <= `TET_STATE_GAMEOVER;
                            ghost_busy <= 1'b0;
                        end else begin
                            state <= `TET_STATE_PLAY;
                            ghost_busy <= 1'b1;
                            if (!spawn_is_hold)
                                hold_used <= 1'b0;
                        end
                    end
                end

                `TET_STATE_PAUSE: begin
                    if (action_left && action_right)
                        state <= `TET_STATE_PLAY;
                end

                `TET_STATE_GAMEOVER: begin
                    if (action_rotate && action_drop) begin
                        current_piece   <= bag_piece(random_bag_seed, 3'd0);
                        next_piece      <= bag_piece(random_bag_seed, 3'd1);
                        bag_seed        <= random_bag_seed;
                        bag_pos         <= 3'd2;
                        current_rot     <= 2'd0;
                        current_x       <= 5'sd3;
                        current_y       <= 6'sd0;
                        ghost_y         <= 6'sd0;
                        ghost_work_y    <= 6'sd0;
                        ghost_busy      <= 1'b0;
                        rotate_pending  <= 1'b0;
                        lock_active     <= 1'b0;
                        lock_phase      <= 1'b0;
                        grounded        <= 1'b0;
                        lock_delay_counter <= 6'd0;
                        lock_reset_count <= 4'd0;
                        ground_probe_pending <= 1'b0;
                        lock_above_top  <= 1'b0;
                        line_scan_active <= 1'b0;
                        line_scan_done  <= 1'b0;
                        line_scan_phase <= 1'b0;
                        compact_active  <= 1'b0;
                        compact_phase   <= 1'b0;
                        score           <= 23'd0;
                        lines           <= 10'd0;
                        level           <= 7'd0;
                        combo           <= 5'd0;
                        b2b             <= 1'b0;
                        hold_piece      <= `TET_I;
                        hold_valid      <= 1'b0;
                        hold_used       <= 1'b0;
                        time_seconds    <= 8'd120;
                        second_divider  <= 6'd0;
                        spawn_piece     <= bag_piece(random_bag_seed, 3'd0);
                        spawn_advance_bag <= 1'b1;
                        spawn_is_hold   <= 1'b0;
                        clear_mask      <= 20'd0;
                        gravity_counter <= 5'd0;
                        board_clear_active <= 1'b1;
                        board_clear_row <= 5'd0;
                        state           <= `TET_STATE_SPAWN;
                    end
                end

                default: state <= `TET_STATE_ATTRACT;
            endcase
        end
    end

endmodule
