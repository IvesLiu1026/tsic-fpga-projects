`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module game_input_integration_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg left_level = 0;
    reg action_level = 0;
    reg right_level = 0;
    wire left_press;
    wire action_press;
    wire right_press;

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
    wire [23:0] score;
    wire [23:0] high_score;
    wire [15:0] run_frames;
    wire [1:0] relay_count;
    wire [9:0] scroll;
    wire signed [5:0] curve;
    wire [5:0] row_valid_bus;
    wire [47:0] row_depth_bus;
    wire [17:0] row_obstacle_bus;
    wire [17:0] row_pickup_bus;
    wire [11:0] row_kind_bus;
    wire [5:0] row_switched_bus;
    wire [47:0] row_y_bus;
    wire [47:0] row_spread_bus;
    wire [23:0] row_scale_bus;

    always #2 clk = ~clk;

    last_signal_input_mapper mapper (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .left_level(left_level), .action_level(action_level),
        .right_level(right_level), .left_press(left_press),
        .action_press(action_press), .right_press(right_press)
    );

    last_signal_state #(
        .START_SPAWN(200),
        .JUMP_FRAMES(12),
        .SECTOR_FRAMES(4)
    ) dut (.*);

    task queue_buttons;
        input [2:0] levels;
        begin
            @(negedge clk);
            {right_level, action_level, left_level} = levels;
            @(posedge clk);
            @(negedge clk);
            {right_level, action_level, left_level} = 3'b000;
            @(posedge clk);
        end
    endtask

    task frame;
        begin
            @(negedge clk);
            frame_tick = 1'b1;
            @(posedge clk);
            #1;
            @(negedge clk);
            frame_tick = 1'b0;
            repeat (40) @(posedge clk);
        end
    endtask

    integer frames;
    reg [23:0] saved_high;
    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;
        frame();
        if ((state !== `LS_STATE_TITLE) ||
            (prompt_kind !== `LS_PROMPT_LINK))
            $fatal(1, "reset did not enter TITLE/LINK");

        // This specifically proves the mapper pulse is visible to state on
        // the frame edge (the two blocks share the same pixel clock).
        queue_buttons(3'b010);
        frame();
        if ((state !== `LS_STATE_PLAY) || (player_lane !== 1))
            $fatal(1, "buffered ACTION did not leave TITLE");

        queue_buttons(3'b001);
        frame();
        if (player_lane !== 0)
            $fatal(1, "buffered LEFT did not change lane");

        queue_buttons(3'b101);
        frame();
        if (player_lane !== 0)
            $fatal(1, "LEFT+RIGHT was not neutral in integrated state");

        queue_buttons(3'b100);
        frame();
        if (player_lane !== 1)
            $fatal(1, "buffered RIGHT did not change lane");

        queue_buttons(3'b010);
        frame();
        if (jump_timer !== 12)
            $fatal(1, "grounded ACTION did not start jump");

        frames = 0;
        while ((state != `LS_STATE_RESULT) && (frames < 20)) begin
            frame();
            frames = frames + 1;
        end
        if ((state !== `LS_STATE_RESULT) || (relay_count !== 3) ||
            (run_frames !== 12) || (health !== 3))
            $fatal(1, "three parameterized sectors did not finish cleanly");

        frame(); // final PLAY scan commits here; high score sees old score
        frame(); // high score captures the committed final score
        if ((high_score == 0) || (high_score !== score))
            $fatal(1, "RESULT did not retain high score");
        saved_high = high_score;

        queue_buttons(3'b010);
        frame();
        if ((state !== `LS_STATE_PLAY) || (score !== 0) ||
            (run_frames !== 0) || (relay_count !== 0) ||
            (health !== 3) || (high_score !== saved_high))
            $fatal(1, "restart did not reset run while retaining high score");

        $display("PASS: mapper/state TITLE, lanes, neutral, jump, sectors, RESULT, restart");
        $finish;
    end
endmodule
