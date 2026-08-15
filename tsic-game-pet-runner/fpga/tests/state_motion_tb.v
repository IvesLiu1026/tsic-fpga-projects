`timescale 1ns/1ps
`include "game/pet_run_defs.vh"

module state_motion_tb;
    reg clk=0,resetn=0,frame_tick=0;
    reg btn_jump=0,btn_slide=0,btn_pause=0;
    wire [1:0] state;
    wire [15:0] frame_id;
    wire [11:0] player_y_q4;
    wire signed [8:0] player_vy_q4;
    wire [1:0] jump_count;
    wire [5:0] air_frames,slide_timer;
    wire [6:0] inv_timer;
    wire shield;
    wire [8:0] magnet_timer,double_timer;
    wire [4:0] spin_timer;
    wire [13:0] energy_q4;
    wire [11:0] jelly_total;
    wire [6:0] combo;
    wire [23:0] score,high_score;
    wire [15:0] travel;
    wire [9:0] scroll;
    wire [4:0] collect_flash,hit_flash;
    wire [6:0] pattern_flash;
    wire pattern_active;
    wire [3:0] pattern_id;
    wire signed [11:0] pattern_origin;
    wire [17:0] jelly_collected;
    wire [2:0] hazard_hit;
    wire power_present,power_got,food_present,food_got;
    wire [1:0] power_kind,tier;
    wire [2:0] speed;
    wire [8:0] core_width,total_width,power_xoff,food_xoff;
    wire [2:0] route_valid,hazard_valid;
    wire [26:0] route_base_bus,hazard_x_bus;
    wire [14:0] route_count_bus;
    wire [11:0] route_profile_bus;
    wire [4:0] pattern_jelly_count;
    wire [8:0] hazard_type_bus;
    wire [20:0] hazard_width_bus;
    integer frames;

    always #1 clk=~clk;
    pet_run_state dut(.*);

    task frame;
        begin
            repeat(4) @(negedge clk);
            frame_tick=1; @(negedge clk); frame_tick=0;
        end
    endtask
    task press_jump_frame;
        begin
            btn_jump=1; repeat(2) @(negedge clk); frame(); btn_jump=0;
            repeat(2) @(negedge clk);
        end
    endtask
    task press_slide_frame;
        begin
            btn_slide=1; repeat(2) @(negedge clk); frame(); btn_slide=0;
            repeat(2) @(negedge clk);
        end
    endtask
    task tap_pause;
        begin
            btn_pause=1; repeat(2) @(negedge clk); frame(); btn_pause=0;
            repeat(2) @(negedge clk);
        end
    endtask

    initial begin
        repeat(4) @(negedge clk); resetn=1;
        frame();
        if(state!==`PR_STATE_TITLE) $fatal(1,"reset must enter title");

        press_jump_frame();
        if(state!==`PR_STATE_PLAY||player_y_q4!==12'd2656)
            $fatal(1,"title input must start a clean grounded run");

        press_jump_frame();
        if(jump_count!==1||player_vy_q4!==-9'sd85||player_y_q4!==12'd2571)
            $fatal(1,"first jump fixed-point sequence mismatch");

        frame();
        press_jump_frame();
        if(jump_count!==1) $fatal(1,"second jump was accepted before four air frames");
        frame();
        press_jump_frame();
        if(jump_count!==2||player_vy_q4!==-9'sd77)
            $fatal(1,"delayed second jump was not accepted");
        press_jump_frame();
        if(jump_count!==2) $fatal(1,"third jump must be rejected");

        frames=0;
        while(player_y_q4!=12'd2656 && frames<100) begin frame(); frames=frames+1; end
        if(player_y_q4!==12'd2656||jump_count!==0) $fatal(1,"landing did not reset jump count");

        press_slide_frame();
        if(slide_timer!==6'd32) $fatal(1,"ground slide must start at 32 frames");
        tap_pause();
        if(state!==`PR_STATE_PAUSE) $fatal(1,"BTN5 did not pause");
        tap_pause();
        if(state!==`PR_STATE_PLAY) $fatal(1,"BTN5 did not resume");

        $display("PASS: title, fixed-point double jump, landing, slide, and pause flow");
        $finish;
    end
endmodule
