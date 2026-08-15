`timescale 1ns/1ps
`include "game/tetris_defs.vh"

module tetris_core_tb;
    reg clk;
    reg reset_n;
    reg frame_tick;
    reg action_left;
    reg action_right;
    reg action_rotate;
    reg action_drop;
    reg action_hold;
    reg [3:0] board_read_x;
    reg [4:0] board_read_y;

    wire [799:0] board_flat;
    wire [3:0] board_read_data;
    wire [2:0] current_piece;
    wire [1:0] current_rot;
    wire signed [4:0] current_x;
    wire signed [5:0] current_y;
    wire signed [5:0] ghost_y;
    wire [2:0] next_piece;
    wire [2:0] hold_piece;
    wire hold_valid, hold_used, blitz_mode;
    wire [7:0] time_seconds;
    wire [11:0] time_bcd;
    wire [2:0] state;
    wire [19:0] clear_mask;
    wire [2:0] clear_phase;
    wire [22:0] score;
    wire [22:0] high_score;
    wire [9:0] lines;
    wire [6:0] level;
    wire [4:0] combo;
    wire b2b;
    wire [27:0] score_bcd;
    wire [27:0] high_bcd;
    wire [11:0] lines_bcd;
    wire [7:0] level_bcd;

    integer failures;
    integer i;
    integer wait_count;
    integer seed_index;
    integer pos_index;
    integer seen_mask;
    integer bags_valid;
    integer valid_seed_count;
    reg [13:0] previous_seed;

    tetris_core #(
        .CLEAR_FRAMES(4),
        .LOCK_DELAY_FRAMES(4),
        .LOCK_RESET_LIMIT(2)
    ) dut (
        .clk(clk),
        .reset_n(reset_n),
        .frame_tick(frame_tick),
        .action_left(action_left),
        .action_right(action_right),
        .action_rotate(action_rotate),
        .action_drop(action_drop),
        .action_hold(action_hold),
        .board_read_x(board_read_x),
        .board_read_y(board_read_y),
        .board_flat(board_flat),
        .board_read_data(board_read_data),
        .current_piece(current_piece),
        .current_rot(current_rot),
        .current_x(current_x),
        .current_y(current_y),
        .ghost_y(ghost_y),
        .next_piece(next_piece),
        .hold_piece(hold_piece),
        .hold_valid(hold_valid),
        .hold_used(hold_used),
        .blitz_mode(blitz_mode),
        .time_seconds(time_seconds),
        .time_bcd(time_bcd),
        .state(state),
        .clear_mask(clear_mask),
        .clear_phase(clear_phase),
        .score(score),
        .high_score(high_score),
        .lines(lines),
        .level(level),
        .combo(combo),
        .b2b(b2b),
        .score_bcd(score_bcd),
        .high_bcd(high_bcd),
        .lines_bcd(lines_bcd),
        .level_bcd(level_bcd)
    );

    always #5 clk = ~clk;

    task check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (!condition) begin
                failures = failures + 1;
                $display("FAIL: %0s (t=%0t)", message, $time);
            end else begin
                $display("PASS: %0s", message);
            end
        end
    endtask

    task hold_control;
        integer hold_wait;
        begin
            @(negedge clk); action_hold = 1;
            @(negedge clk); action_hold = 0;
            hold_wait = 0;
            while ((state != `TET_STATE_PLAY) && (hold_wait < 80)) begin
                @(negedge clk); hold_wait = hold_wait + 1;
            end
            repeat (2) @(negedge clk);
        end
    endtask

    task controls;
        input l;
        input r;
        input a;
        input d;
        integer collision_wait;
        begin
            @(negedge clk);
            action_left   = l;
            action_right  = r;
            action_rotate = a;
            action_drop   = d;
            @(negedge clk);
            action_left   = 0;
            action_right  = 0;
            action_rotate = 0;
            action_drop   = 0;
            // A pulse is latched into the sequential collision scanner.  Wait
            // for that request (if any) and its response to retire.
            @(negedge clk);
            collision_wait = 0;
            while (dut.collision_busy && (collision_wait < 80)) begin
                @(negedge clk);
                collision_wait = collision_wait + 1;
            end
            @(negedge clk);
        end
    endtask

    task video_frame;
        begin
            @(negedge clk);
            frame_tick = 1;
            @(negedge clk);
            frame_tick = 0;
        end
    endtask

    initial begin
        clk = 0;
        reset_n = 0;
        frame_tick = 0;
        action_left = 0;
        action_right = 0;
        action_rotate = 0;
        action_drop = 0;
        action_hold = 0;
        board_read_x = 0;
        board_read_y = 0;
        failures = 0;

        repeat (3) @(negedge clk);
        reset_n = 1;
        repeat (2) @(negedge clk);
        check(state == `TET_STATE_ATTRACT, "reset enters attract state");

        // Exhaust every valid Fisher-Yates code: there must be exactly 7!
        // encodings and every one must contain the seven pieces once.
        bags_valid = 1;
        valid_seed_count = 0;
        for (seed_index = 0; seed_index < 16384; seed_index = seed_index + 1) begin
            if ((seed_index[13:11] <= 6) && (seed_index[10:8] <= 5) &&
                (seed_index[7:5] <= 4) && (seed_index[2:1] <= 2)) begin
                valid_seed_count = valid_seed_count + 1;
                seen_mask = 0;
                for (pos_index = 0; pos_index < 7; pos_index = pos_index + 1)
                    seen_mask = seen_mask |
                        (1 << dut.bag_piece(seed_index[13:0], pos_index[2:0]));
                if (seen_mask != 7'h7f)
                    bags_valid = 0;
            end
        end
        check(bags_valid && (valid_seed_count == 5040),
              "all 5040 Fisher-Yates bags contain seven unique pieces");

        // START samples the free-running LFSR instead of forcing seed zero.
        controls(0, 0, 1, 0);
        wait_count = 0;
        while ((state != `TET_STATE_PLAY) && (wait_count < 80)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(state == `TET_STATE_PLAY, "rotate starts game from attract screen");
        check((current_piece == dut.bag_piece(dut.bag_seed, 3'd0)) &&
              (next_piece == dut.bag_piece(dut.bag_seed, 3'd1)),
              "start queue comes from sampled fair bag");
        check((current_x == 3) && (current_y == 0), "piece spawns at x=3 y=0");

        // Pin the following movement/scoring checks to I,J while randomness is
        // tested independently above.
        @(negedge clk);
        dut.current_piece = `TET_I;
        dut.next_piece = `TET_J;
        dut.current_rot = 0;
        dut.current_x = 3;
        dut.current_y = 0;
        dut.ghost_y = 0;
        dut.ghost_work_y = 0;
        dut.ghost_busy = 1;
        dut.collision_busy = 0;
        dut.collision_done = 0;
        dut.bag_seed = 0;
        dut.bag_pos = 2;

        repeat (800) @(negedge clk);
        check(ghost_y == 18, "iterative ghost converges to horizontal-I landing row");

        // MOVE and ROTATE, including legal negative origin used by I wall kick.
        controls(1, 0, 0, 0);
        check(current_x == 2, "left action moves active piece");
        controls(0, 0, 1, 0);
        repeat (2) @(negedge clk);
        check(current_rot == 1, "rotate action rotates active piece clockwise");
        controls(1, 0, 0, 0);
        controls(1, 0, 0, 0);
        controls(1, 0, 0, 0);
        controls(1, 0, 0, 0);
        controls(1, 0, 0, 0);
        check(current_x == -2, "collision prevents vertical I from leaving left wall");

        // PAUSE must freeze gameplay even when frame ticks continue.
        controls(1, 1, 0, 0);
        check(state == `TET_STATE_PAUSE, "left+right chord pauses");
        wait_count = current_y;
        repeat (35) video_frame();
        check(current_y == wait_count, "pause freezes gravity");
        controls(1, 1, 0, 0);
        check(state == `TET_STATE_PLAY, "left+right chord resumes");

        // HARD DROP is pipelined at the system clock and locks on the floor.
        controls(0, 0, 1, 1);
        wait_count = 0;
        while ((state != `TET_STATE_PLAY) && (wait_count < 800)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(wait_count < 800, "rotate+drop hard drop locks and spawns next piece");
        check(current_piece == `TET_J, "hard drop advances seven-bag queue");
        board_read_x = 0;
        board_read_y = 19;
        @(posedge clk);
        #1;
        check(dut.u_board.mem[19][0] && (board_read_data != 0),
              "hard-dropped vertical I occupies bottom row and read port");
        check(score >= 32, "hard drop awards two points per descended row");

        // Arrange a one-line completion.  This direct board setup isolates the
        // lock/scan/animation/compaction pipeline from unrelated placements.
        @(negedge clk);
        for (i = 0; i < 20; i = i + 1)
            dut.u_board.mem[i] = 10'd0;
        dut.current_piece = `TET_I;
        dut.current_rot = 0;
        dut.current_x = 3;
        dut.current_y = 18;
        dut.ghost_y = 18;
        dut.ghost_work_y = 18;
        dut.ghost_busy = 0;
        dut.collision_busy = 0;
        dut.collision_done = 0;
        dut.state = `TET_STATE_PLAY;
        dut.score = 0;
        dut.lines = 0;
        dut.level = 0;
        dut.combo = 0;
        dut.b2b = 0;
        dut.grounded = 0;
        dut.gravity_counter = 0;
        dut.lock_delay_counter = 0;
        dut.lock_reset_count = 0;
        dut.ground_probe_pending = 0;

        controls(0, 0, 0, 1);
        check((state == `TET_STATE_PLAY) && dut.grounded,
              "blocked soft drop starts lock delay instead of locking");
        repeat (2) video_frame();
        check((state == `TET_STATE_PLAY) && (dut.lock_delay_counter == 2),
              "grounded piece remains adjustable during lock delay");

        controls(1, 0, 0, 0);
        wait_count = 0;
        while ((dut.ground_probe_pending || dut.collision_busy ||
                dut.collision_done || dut.ghost_busy) &&
               (wait_count < 200)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check((current_x == 2) && dut.grounded &&
              (dut.lock_delay_counter == 0) &&
              (dut.lock_reset_count == 1),
              "successful grounded move resets delay and rechecks floor");

        // Complete the row around the adjusted I placement at columns 2..5.
        for (i = 0; i < 10; i = i + 1)
            if ((i < 2) || (i > 5))
                dut.u_board.mem[19][i] = 1'b1;
        repeat (3) video_frame();
        check(state == `TET_STATE_PLAY,
              "piece does not lock before final delay frame");
        video_frame();
        wait_count = 0;
        while ((state != `TET_STATE_CLEAR) && (wait_count < 160)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(state == `TET_STATE_CLEAR, "completed row enters clear animation");
        check(clear_mask[19] && (lines == 1), "line scan marks bottom row and updates line count");
        check(score == 100, "single line at level zero scores 100");
        repeat (160) @(negedge clk);
        check(lines_bcd == 12'h001, "line count BCD mirrors binary HUD value");

        repeat (4) video_frame();
        wait_count = 0;
        while ((state != `TET_STATE_PLAY) && (wait_count < 120)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(state == `TET_STATE_PLAY, "clear animation compacts board and spawns");
        check(dut.u_board.mem[19] == 0,
              "cleared bottom row is removed without framebuffer");

        // Dedicated fifth button stores once per active piece and advances the
        // queue only when the HOLD slot was empty.
        wait_count = current_piece;
        hold_control();
        check(hold_valid && hold_piece == wait_count[2:0],
              "hold button stores the outgoing piece");
        check(hold_used, "hold is limited to once per active piece");
        wait_count = current_piece;
        hold_control();
        check(current_piece == wait_count[2:0], "second hold before lock is ignored");

        // A piece that locks with occupied cells above row zero is a top-out;
        // those invisible cells must not be discarded and followed by spawn.
        @(negedge clk);
        dut.current_piece = `TET_I;
        dut.current_rot = 0;
        dut.current_x = 3;
        dut.current_y = -2;
        dut.state = `TET_STATE_LOCK_SCAN;
        dut.lock_active = 1;
        dut.lock_index = 0;
        dut.lock_phase = 0;
        dut.lock_above_top = 0;
        dut.line_scan_active = 0;
        wait_count = 0;
        while ((state != `TET_STATE_GAMEOVER) && (wait_count < 100)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(state == `TET_STATE_GAMEOVER,
              "locking above the visible board triggers top-out");

        // BLITZ counts gameplay frames but not pause and ends exactly at zero.
        @(negedge clk);
        dut.blitz_mode = 1;
        dut.time_seconds = 1;
        dut.second_divider = 59;
        dut.state = `TET_STATE_PLAY;
        video_frame();
        repeat (2) @(negedge clk);
        check(state == `TET_STATE_GAMEOVER && time_seconds == 0,
              "2:00 mode expires into game over at zero");

        // GAMEOVER restart preserves high score but resets the run and board.
        @(negedge clk);
        dut.state = `TET_STATE_GAMEOVER;
        dut.score = 1234;
        dut.u_board.mem[10] = 10'h3ff;
        previous_seed = dut.bag_seed;
        repeat (37) @(negedge clk);
        controls(0, 0, 1, 1);
        wait_count = 0;
        while ((state != `TET_STATE_PLAY) && (wait_count < 80)) begin
            @(negedge clk);
            wait_count = wait_count + 1;
        end
        check(state == `TET_STATE_PLAY, "rotate+drop restarts from game over");
        check(dut.bag_seed != previous_seed,
              "restart timing selects a different fair bag seed");
        check(score == 0 && lines == 0 && level == 0, "restart resets run statistics");
        check(high_score == 1234, "restart preserves high score");
        check(dut.u_board.mem[10] == 0,
              "restart clears playfield");
        repeat (160) @(negedge clk);
        check(high_bcd == 28'h0001234, "high score BCD output is renderer-ready");

        if (failures == 0) begin
            $display("ALL TETRIS CORE TESTS PASSED");
            $finish;
        end else begin
            $display("%0d TETRIS CORE TEST(S) FAILED", failures);
            $fatal(1);
        end
    end
endmodule
