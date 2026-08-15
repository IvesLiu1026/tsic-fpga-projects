`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module game_collision_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg left_press = 0;
    reg action_press = 0;
    reg right_press = 0;
    wire [1:0] state;
    wire [1:0] player_lane;
    wire [5:0] jump_timer;
    wire [1:0] health;
    wire [6:0] invuln;
    wire [4:0] hit_flash;
    wire [4:0] action_flash;
    wire [1:0] prompt_kind;
    wire [2:0] prompt_slot;
    wire [3:0] chain;
    wire [23:0] score, high_score;
    wire [15:0] run_frames;
    wire [1:0] relay_count;
    wire [9:0] scroll;
    wire signed [5:0] curve;
    wire [5:0] row_valid_bus, row_switched_bus;
    wire [47:0] row_depth_bus, row_y_bus, row_spread_bus;
    wire [17:0] row_obstacle_bus, row_pickup_bus;
    wire [11:0] row_kind_bus;
    wire [23:0] row_scale_bus;

    always #2 clk = ~clk;

    last_signal_state #(
        .START_SPAWN(200),
        .DEPTH_STEP_FP(256),
        .JUMP_FRAMES(20),
        .JUMP_CLEAR_MIN(4),
        .INVULN_FRAMES(2),
        .SECTOR_FRAMES(1000)
    ) dut (.*);

    task frame;
        begin
            @(negedge clk); frame_tick = 1'b1;
            @(posedge clk); #1;
            @(negedge clk); frame_tick = 1'b0;
            repeat (40) @(posedge clk);
        end
    endtask

    task action_frame;
        begin
            action_press = 1'b1;
            frame();
            action_press = 1'b0;
        end
    endtask

    task inject_crossing;
        input [2:0] obstacle;
        input [2:0] pickup;
        input [1:0] kind_in;
        begin
            @(negedge clk);
            dut.row_valid[0] = 1'b1;
            dut.row_depth_fp[0] = 17'd58624; // 229.0, crosses 230 next frame
            dut.row_obstacle[0] = obstacle;
            dut.row_pickup[0] = pickup;
            dut.row_kind[0] = kind_in;
            dut.row_switched[0] = 1'b0;
            frame();
            @(negedge clk);
            dut.row_valid[0] = 1'b0;
        end
    endtask

    reg [23:0] score_before;
    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;
        action_frame();
        if (state !== `LS_STATE_PLAY)
            $fatal(1, "could not start collision test");

        score_before = score;
        inject_crossing(3'b000, 3'b010, `LS_KIND_RELAY);
        if ((score !== score_before) || (chain !== 0) ||
            !dut.scan_results_ready)
            $fatal(1, "row event leaked into visible state before next frame");
        frame();
        if ((health !== 3) || (chain !== 1) || (score < score_before + 50))
            $fatal(1, "safe relay pickup did not score/chain");

        action_frame();
        if (jump_timer !== 20)
            $fatal(1, "jump setup failed");
        score_before = score;
        inject_crossing(3'b010, 3'b000, `LS_KIND_JUMP);
        // The +1 visible here belongs to the preceding ACTION frame; the
        // current row's +25 style reward is still serialized.
        if ((health !== 3) || (score !== score_before + 1) ||
            !dut.scan_results_ready)
            $fatal(1, "style event committed before the next frame");
        frame();
        if ((health !== 3) || (chain < 3) || (score < score_before + 25))
            $fatal(1, "airborne JUMP row was not cleared as style event");

        // BLOCK ignores jump and causes damage.
        inject_crossing(3'b010, 3'b000, `LS_KIND_BLOCK);
        if (health !== 3)
            $fatal(1, "serialized BLOCK damaged before commit frame");
        frame();
        if ((health !== 2) || (invuln !== 2) || (chain !== 0))
            $fatal(1, "BLOCK did not damage/reset chain");

        // An immediate second crossing is absorbed by invulnerability.
        inject_crossing(3'b010, 3'b000, `LS_KIND_SWITCH);
        frame();
        if (health !== 2)
            $fatal(1, "invulnerability did not absorb repeated collision");

        // SWITCH is not jump-clearable: avoiding its lane or rotating it is
        // required.  Jump is still active here.
        inject_crossing(3'b010, 3'b000, `LS_KIND_SWITCH);
        if (health !== 2)
            $fatal(1, "serialized SWITCH damaged before commit frame");
        frame();
        if (health !== 1)
            $fatal(1, "unrotated SWITCH was incorrectly jump-clearable");
        frame();
        frame();

        inject_crossing(3'b010, 3'b000, `LS_KIND_BLOCK);
        if ((health !== 1) || (state !== `LS_STATE_PLAY))
            $fatal(1, "fatal BLOCK committed without one-frame latency");
        frame();
        if ((health !== 0) || (state !== `LS_STATE_RESULT))
            $fatal(1, "third unprotected hit did not end run");
        frame();
        if ((high_score == 0) || (high_score !== score))
            $fatal(1, "fatal RESULT did not retain score");

        $display("PASS: depth crossing, pickup, jump clear, BLOCK/SWITCH, HP/invulnerability");
        $finish;
    end
endmodule
