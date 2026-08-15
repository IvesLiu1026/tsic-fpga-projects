`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module state_lifecycle_tb;
    localparam MAX_OBJ = 6;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg btn_left = 0;
    reg btn_action = 0;
    reg btn_right = 0;
    wire [1:0] game_state;
    wire mode_spider;
    wire [8:0] player_x;
    wire [7:0] player_y;
    wire [15:0] score;
    wire [6:0] time_left;
    wire [2:0] health;
    wire shield_on;
    wire [3:0] hormone;
    wire [5:0] combo;
    wire [7:0] obstacle_count;
    wire [1:0] aim_step;
    wire [5:0] web_charge;
    wire web_attached;
    wire [8:0] anchor_x;
    wire [7:0] anchor_y;
    wire [6:0] spider_time;
    wire [MAX_OBJ-1:0] obj_valid_bus;
    wire [MAX_OBJ*3-1:0] obj_kind_bus;
    wire [MAX_OBJ*9-1:0] obj_x_bus;
    wire [MAX_OBJ*8-1:0] obj_y_bus;
    wire hit_pulse, pickup_pulse, mode_pulse;

    always #2 clk = ~clk;

    spider_survival_state #(
        .FPS(2), .RUN_SECONDS(10), .SPIDER_SECONDS(3),
        .MAX_OBJ(MAX_OBJ), .START_SPAWN_FRAMES(500),
        .JUMP_FRAMES(4), .JUMP_STEP(4)
    ) dut (.*);

    task frame;
        begin
            @(negedge clk); frame_tick = 1;
            @(posedge clk); #1;
            @(negedge clk); frame_tick = 0;
            repeat (10) @(posedge clk);
        end
    endtask

    task reset_dut;
        begin
            @(negedge clk); resetn = 0;
            @(posedge clk); #1;
            @(negedge clk); resetn = 1;
        end
    endtask

    integer guard;
    initial begin
        repeat (3) @(posedge clk);
        reset_dut();
        if ((game_state !== `SS_STATE_TITLE) || (health !== 3) ||
            (score !== 0) || (player_y !== `SS_GROUND_Y))
            $fatal(1, "reset contract failed");

        btn_action = 1;
        frame();
        btn_action = 0;
        frame();
        if ((game_state !== `SS_STATE_PLAY) || (time_left > 10))
            $fatal(1, "ACTION did not start a fresh run");

        btn_left = 1;
        frame();
        btn_left = 0;
        if (player_x !== 36)
            $fatal(1, "Peter LEFT run step failed: x=%0d", player_x);
        frame();
        btn_right = 1;
        frame();
        btn_right = 0;
        if (player_x !== 40)
            $fatal(1, "Peter RIGHT run step failed: x=%0d", player_x);
        frame();

        btn_action = 1;
        frame();
        btn_action = 0;
        frame();
        if ((dut.jump_timer == 0) || (player_y >= `SS_GROUND_Y))
            $fatal(1, "Peter ACTION did not begin a visible jump");

        // Synchronous reset must abandon PLAY and clear transient state.
        reset_dut();
        if ((game_state !== `SS_STATE_TITLE) || mode_spider ||
            web_attached || (combo !== 0) || (health !== 3))
            $fatal(1, "mid-run reset did not return to TITLE");

        btn_action = 1;
        frame();
        btn_action = 0;
        guard = 0;
        while ((game_state != `SS_STATE_RESULT) && (guard < 30)) begin
            frame();
            guard = guard + 1;
        end
        if ((game_state !== `SS_STATE_RESULT) || (time_left !== 0))
            $fatal(1, "60 Hz timer did not reach RESULT");

        btn_action = 1;
        frame();
        btn_action = 0;
        if ((game_state !== `SS_STATE_PLAY) || (score !== 0) ||
            (health !== 3) || shield_on || (hormone !== 0) ||
            (combo !== 0) || (obstacle_count !== 0))
            $fatal(1, "RESULT retry did not clear the run");

        $display("PASS: reset/start, Peter run+jump, timer RESULT and retry");
        $finish;
    end
endmodule
