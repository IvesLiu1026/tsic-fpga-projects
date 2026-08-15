`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module state_timer_spawn_tb;
    localparam MAX_OBJ = 6;
    reg clk = 0, resetn = 0, frame_tick = 0;
    reg btn_left = 0, btn_action = 0, btn_right = 0;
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
        .FPS(2), .RUN_SECONDS(4), .SPIDER_SECONDS(2),
        .MAX_OBJ(MAX_OBJ), .START_SPAWN_FRAMES(0),
        .SPAWN_BASE_FRAMES(1), .SPAWN_STEP_FRAMES(0),
        .DIFFICULTY_SECONDS(1)
    ) dut (.*);

    task frame;
        begin
            @(negedge clk); frame_tick = 1;
            @(posedge clk); #1;
            @(negedge clk); frame_tick = 0;
            repeat (10) @(posedge clk);
        end
    endtask

    integer guard;
    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk); resetn = 1;
        btn_action = 1;
        frame();
        btn_action = 0;

        guard = 0;
        while ((game_state != `SS_STATE_RESULT) && (guard < 16)) begin
            frame();
            guard = guard + 1;
        end
        if ((game_state !== `SS_STATE_RESULT) || (time_left !== 0))
            $fatal(1, "short run did not end on parameterized timer");
        if ((dut.difficulty !== 3) || (obstacle_count === 0))
            $fatal(1, "difficulty ramp or spawned-hazard counter failed");

        btn_action = 1;
        frame();
        btn_action = 0;
        if ((game_state !== `SS_STATE_PLAY) || (time_left !== 4) ||
            (obstacle_count !== 0) || (dut.difficulty !== 0) ||
            (obj_valid_bus !== 0))
            $fatal(1, "retry did not clear timer/difficulty/slots/counter");

        $display("PASS: difficulty cadence, deterministic hazard count, timer and retry clear");
        $finish;
    end
endmodule
