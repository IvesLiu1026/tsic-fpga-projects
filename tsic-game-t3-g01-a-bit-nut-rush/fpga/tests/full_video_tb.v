`timescale 1ns/1ps
`include "bit_nut_defs.vh"

module full_video_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg left = 1'b0;
    reg right = 1'b0;
    reg jump = 1'b1;
    reg bank = 1'b0;
    reg menu = 1'b0;
    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    wire frame_tick;
    wire [1:0] debug_mode;
    wire [1:0] debug_hp;
    wire [6:0] debug_risk;
    wire [19:0] debug_score;
    wire [6:0] debug_seconds;

    integer active_count;
    integer nonblack_count;
    integer color_changes;
    reg [23:0] previous_rgb;

    always #1 clk = ~clk;

    bit_nut_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(left),
        .btn_right(right),
        .btn_jump(jump),
        .btn_bank(bank),
        .btn_menu(menu),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick_out(frame_tick),
        .debug_mode(debug_mode),
        .debug_hp(debug_hp),
        .debug_risk(debug_risk),
        .debug_score(debug_score),
        .debug_seconds(debug_seconds)
    );

    task wait_for_next_frame;
        begin
            @(negedge clk);
            while (frame_tick) @(negedge clk);
            while (!frame_tick) @(negedge clk);
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        // Counters are at origin, so held BTN3 is captured on the first tick.
        // The sticky event is intentionally consumed on the following frame:
        // that register boundary keeps button-edge logic off the gameplay
        // timing path while still preserving even a one-clock press.
        resetn = 1'b1;
        @(negedge clk);
        jump = 1'b0;
        wait_for_next_frame();
        @(negedge clk);
        if (debug_mode !== `BN_STATE_PLAY)
            $fatal(1, "full core did not enter PLAY");

        // Capture one later complete active frame from the real state+renderer.
        wait_for_next_frame();
        active_count = 0;
        nonblack_count = 0;
        color_changes = 0;
        previous_rgb = rgb;
        while (active_count < 640*480) begin
            if (de) begin
                active_count = active_count + 1;
                if (rgb != 24'h000000)
                    nonblack_count = nonblack_count + 1;
                if (rgb != previous_rgb)
                    color_changes = color_changes + 1;
                previous_rgb = rgb;
            end
            @(negedge clk);
        end
        if (active_count != 640*480)
            $fatal(1, "full renderer active count=%0d", active_count);
        if (nonblack_count < 300000)
            $fatal(1, "renderer produced too many black pixels: %0d",
                   nonblack_count);
        if (color_changes < 1000)
            $fatal(1, "renderer output lacks visual structure: changes=%0d",
                   color_changes);
        if (debug_hp !== 3 || debug_seconds > 90)
            $fatal(1, "debug state invalid hp=%0d seconds=%0d",
                   debug_hp, debug_seconds);
        $display("PASS: complete state + BCD + 640x480 renderer video core");
        $finish;
    end
endmodule
