`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module state_spider_mode_tb;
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
        .FPS(4), .RUN_SECONDS(100), .SPIDER_SECONDS(10),
        .MAX_OBJ(MAX_OBJ), .START_SPAWN_FRAMES(1000)
    ) dut (.*);

    task frame;
        begin
            @(negedge clk); frame_tick = 1;
            @(posedge clk); #1;
            @(negedge clk); frame_tick = 0;
            repeat (10) @(posedge clk);
        end
    endtask

    task tap_left;
        begin btn_left=1; frame(); btn_left=0; frame(); end
    endtask
    task tap_right;
        begin btn_right=1; frame(); btn_right=0; frame(); end
    endtask

    task collide_emblem;
        begin
            @(negedge clk);
            dut.obj_valid[0] = 1;
            dut.obj_kind[0]  = `SS_OBJ_EMBLEM;
            dut.obj_x[0]     = player_x;
            dut.obj_y[0]     = player_y;
            frame();
            frame();
        end
    endtask

    integer guard;
    reg [8:0] before_x;
    reg [7:0] before_y;
    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk); resetn = 1;
        btn_action = 1;
        frame();
        btn_action = 0;
        frame();
        collide_emblem();
        if (!mode_spider || !mode_pulse || !pickup_pulse ||
            (spider_time !== 10) || (aim_step !== 1))
            $fatal(1, "emblem did not start Spider mode");

        tap_left();
        if (aim_step !== 0)
            $fatal(1, "LEFT did not select 30-degree aim");
        tap_left();
        if (aim_step !== 0)
            $fatal(1, "aim underflowed below 30 degrees");
        tap_right();
        tap_right();
        tap_right();
        tap_right();
        if (aim_step !== 3)
            $fatal(1, "RIGHT did not saturate at 60-degree aim");

        btn_action = 1;
        frame();
        frame();
        frame();
        frame();
        if ((web_charge < 4) || web_attached)
            $fatal(1, "ACTION hold did not charge/detach web");
        btn_action = 0;
        frame();
        if (!web_attached || (web_charge !== 0) ||
            (anchor_x !== 208) || (anchor_y !== 28))
            $fatal(1, "ACTION release did not attach selected anchor");

        before_x = player_x;
        before_y = player_y;
        frame();
        if ((player_x === before_x) && (player_y === before_y))
            $fatal(1, "attached web did not advance pendulum LUT");
        if (((player_x > before_x) && (player_x - before_x > 9'd8)) ||
            ((before_x > player_x) && (before_x - player_x > 9'd8)) ||
            ((player_y > before_y) && (player_y - before_y > 8'd8)) ||
            ((before_y > player_y) && (before_y - player_y > 8'd8)))
            $fatal(1, "web attach teleported more than 8 pixels in one frame");

        // Detach only for deterministic refresh collision placement.
        @(negedge clk);
        dut.web_attached_reg = 0;
        collide_emblem();
        if (!mode_spider || !mode_pulse || (spider_time !== 10))
            $fatal(1, "second emblem did not refresh Spider timer");

        guard = 0;
        while (mode_spider && (guard < 50)) begin
            frame();
            guard = guard + 1;
        end
        if (mode_spider || (spider_time !== 0) || web_attached ||
            (player_y !== `SS_GROUND_Y))
            $fatal(1, "Spider mode did not expire cleanly");

        $display("PASS: emblem, four-step aim, charge/release, pendulum, refresh/timeout");
        $finish;
    end
endmodule
