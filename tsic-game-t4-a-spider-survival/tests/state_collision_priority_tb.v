`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module state_collision_priority_tb;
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
        .FPS(60), .RUN_SECONDS(100), .SPIDER_SECONDS(20),
        .MAX_OBJ(MAX_OBJ), .START_SPAWN_FRAMES(2000)
    ) dut (.*);

    task frame;
        begin
            @(negedge clk); frame_tick = 1;
            @(posedge clk); #1;
            @(negedge clk); frame_tick = 0;
            repeat (10) @(posedge clk);
        end
    endtask

    task inject_one;
        input [2:0] kind_in;
        begin
            @(negedge clk);
            dut.obj_valid[0] = 1;
            dut.obj_kind[0]  = kind_in;
            dut.obj_x[0]     = player_x;
            dut.obj_y[0]     = player_y;
            frame();
            frame();
        end
    endtask

    reg [15:0] score_before;
    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk); resetn = 1;
        btn_action = 1;
        frame();
        btn_action = 0;
        frame();

        // Eighth web heals when HP is not full.
        @(negedge clk);
        dut.health_reg  = 2;
        dut.hormone_reg = 7;
        inject_one(`SS_OBJ_WEB);
        if ((health !== 3) || (hormone !== 0) || shield_on ||
            !pickup_pulse || (score !== 10) || (combo !== 1))
            $fatal(1, "eighth web did not heal and score");

        // At full HP the same threshold grants exactly one shield.
        @(negedge clk); dut.hormone_reg = 7;
        inject_one(`SS_OBJ_WEB);
        if (!shield_on || (health !== 3) || (hormone !== 0))
            $fatal(1, "full-health hormone reward did not grant shield");

        // Slot 0 is a pickup and slot 1 is a hazard.  Hazard must own the
        // commit despite its larger slot index; web remains for next frame.
        @(negedge clk);
        dut.obj_valid[0] = 1;
        dut.obj_kind[0]  = `SS_OBJ_WEB;
        dut.obj_x[0]     = player_x;
        dut.obj_y[0]     = player_y;
        dut.obj_valid[1] = 1;
        dut.obj_kind[1]  = `SS_OBJ_CAR;
        dut.obj_x[1]     = player_x;
        dut.obj_y[1]     = player_y;
        score_before = score;
        frame();
        frame();
        if (!hit_pulse || pickup_pulse || shield_on || (health !== 3) ||
            (score !== 0) || (combo !== 0) || !dut.obj_valid[0])
            $fatal(1, "hit-before-pickup priority or shield consume failed");

        // The deferred web was scanned after the hazard commit.
        frame();
        if (!pickup_pulse || (score !== 10) || (combo !== 1))
            $fatal(1, "lower-priority web was not deferred to the next frame");

        @(negedge clk);
        dut.score_reg = 100;
        dut.combo_reg = 5;
        inject_one(`SS_OBJ_CAR);
        if ((health !== 2) || (score !== 80) || (combo !== 0) || !hit_pulse)
            $fatal(1, "unshielded Peter hit did not cost HP/20 score");

        inject_one(`SS_OBJ_EMBLEM);
        if (!mode_spider)
            $fatal(1, "emblem setup for Spider penalty failed");
        @(negedge clk); dut.score_reg = 100;
        inject_one(`SS_OBJ_ROOFTOP);
        if ((health !== 1) || (score !== 60) || !hit_pulse)
            $fatal(1, "Spider hazard did not cost HP/40 score");

        inject_one(`SS_OBJ_ROOFTOP);
        if ((game_state !== `SS_STATE_RESULT) || (health !== 0))
            $fatal(1, "fatal hazard did not enter RESULT");

        $display("PASS: combo/hormone heal+shield, hazard priority, HP and score penalties");
        $finish;
    end
endmodule
