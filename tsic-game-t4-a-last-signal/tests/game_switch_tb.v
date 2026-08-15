`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module game_switch_tb;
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
        .JUMP_FRAMES(14),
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

    reg [2:0] rotated_obstacle;
    reg [2:0] rotated_pickup;
    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;
        action_frame();
        if (state !== `LS_STATE_PLAY)
            $fatal(1, "could not start switch test");

        // Put one switch row into the window.  The first frame only selects
        // and publishes it; ACTION is deliberately absent on that frame.
        @(negedge clk);
        dut.row_valid[0] = 1'b1;
        dut.row_depth_fp[0] = 17'd30720; // 120.0 in 8.8 fixed point
        dut.row_obstacle[0] = 3'b011;
        dut.row_pickup[0] = 3'b100;
        dut.row_kind[0] = `LS_KIND_SWITCH;
        dut.row_switched[0] = 1'b0;
        frame();
        if ((prompt_kind !== `LS_PROMPT_SWITCH) || (prompt_slot !== 0))
            $fatal(1, "switch row was not registered as prior-frame context");

        action_frame();
        rotated_obstacle = row_obstacle_bus[2:0];
        rotated_pickup = row_pickup_bus[2:0];
        if ((rotated_obstacle !== 3'b110) ||
            (rotated_pickup !== 3'b001) ||
            !row_switched_bus[0])
            $fatal(1, "ACTION did not rotate obstacle+pickup exactly once");
        if ((action_flash < 11) || !dut.scan_results_ready || (chain != 0))
            $fatal(1, "switch was not serialized for next-frame commit");

        // The registered prompt remains old for this one edge, but switched
        // prevents a second rotation.  Context then falls back to jump.
        action_frame();
        if ((row_obstacle_bus[2:0] !== rotated_obstacle) ||
            (row_pickup_bus[2:0] !== rotated_pickup))
            $fatal(1, "switch row rotated more than once");
        if (jump_timer !== 14)
            $fatal(1, "consumed switch did not fall back to grounded jump");
        if (prompt_kind !== `LS_PROMPT_JUMP)
            $fatal(1, "prompt did not clear consumed switch");
        if ((score < 32) || (chain < 2))
            $fatal(1, "next-frame switch reward/chain commit was missing");

        $display("PASS: prior-frame switch target, atomic rotation, once-only guard");
        $finish;
    end
endmodule
