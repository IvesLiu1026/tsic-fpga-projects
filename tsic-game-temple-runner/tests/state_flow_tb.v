`timescale 1ns/1ps
`include "game/runner_defs.vh"

module state_flow_tb;
    reg clk=0,resetn=0,frame_tick=0;
    reg btn_left=0,btn_right=0,btn_jump=0,btn_slide=0,btn_phase=0;
    wire [1:0] state,player_lane,health;
    wire [5:0] jump_timer,slide_timer,invuln_timer;
    wire [4:0] hit_flash;
    wire [4:0] phase_timer;
    wire [4:0] phase_energy;
    wire [3:0] collect_flash,combo;
    wire [23:0] score,high_score;
    wire [27:0] score_bcd,high_score_bcd;
    wire [9:0] speed_fp,scroll;
    wire signed [5:0] curve;
    wire [7:0] row_valid_bus;
    wire [63:0] row_depth_bus,row_y_bus,row_spread_bus;
    wire [23:0] row_coin_bus,row_obstacle_bus;
    wire [7:0] row_kind_bus;
    wire [31:0] row_scale_bus;
    integer f;
    always #1 clk=~clk;

    runner_state #(.HIT_DEPTH(3),.START_SPAWN(2)) dut(.*);

    task frame;
        begin
            repeat(42) @(negedge clk);
            frame_tick=1; @(negedge clk); frame_tick=0;
        end
    endtask
    task tap_jump;
        begin btn_jump=1; repeat(2) @(negedge clk); btn_jump=0; end
    endtask
    task tap_slide;
        begin btn_slide=1; repeat(2) @(negedge clk); btn_slide=0; end
    endtask
    task tap_phase;
        begin btn_phase=1; repeat(2) @(negedge clk); btn_phase=0; end
    endtask

    initial begin
        repeat(4) @(negedge clk); resetn=1;
        frame();
        if(state!==`STATE_TITLE) $fatal(1,"not in title after reset");

        tap_jump(); frame();
        if(state!==`STATE_PLAY || player_lane!==1) $fatal(1,"title did not start clean run");

        btn_right=1; repeat(2) @(negedge clk); btn_right=0; frame();
        if(player_lane!==2) $fatal(1,"buffered lane input was not consumed");

        tap_phase(); frame();
        if(phase_timer<17 || phase_energy!==0) $fatal(1,"buffered ECHO PHASE did not consume one charge");

        tap_jump(); frame();
        if(jump_timer<40) $fatal(1,"jump buffer did not trigger");

        btn_left=1; btn_right=1; frame(); btn_left=0; btn_right=0;
        if(state!==`STATE_PAUSE) $fatal(1,"left+right chord did not pause");
        tap_slide(); frame();
        if(state!==`STATE_PLAY) $fatal(1,"action did not resume pause");

        // With a near hit depth the legal patterns naturally exercise damage,
        // invulnerability, game over, high-score capture, and restart flow.
        for(f=0;f<1400 && state!=`STATE_OVER;f=f+1) frame();
        if(state!==`STATE_OVER || health!==0) $fatal(1,"runner never reached game over");
        frame(); // high score capture is deliberately decoupled from collision math
        if(high_score==0) $fatal(1,"high score was not retained");
        tap_jump(); frame();
        if(state!==`STATE_PLAY || health!==3 || score!==0) $fatal(1,"restart did not reset run state");

        if(phase_energy!==8) $fatal(1,"restart did not restore the teaching phase charge");

        $display("PASS: title/play/five-button buffers/phase/pause/game-over/restart flow");
        $finish;
    end
endmodule
