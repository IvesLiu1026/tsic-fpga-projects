`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module full_video_compile_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg btn_left = 1'b0;
    reg btn_action = 1'b0;
    reg btn_right = 1'b0;

    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    wire debug_frame_tick;
    wire [1:0] debug_state;
    wire [1:0] debug_player_lane;
    wire [1:0] debug_health;
    wire [1:0] debug_prompt_kind;
    wire [2:0] debug_prompt_slot;
    wire [1:0] debug_relay_count;
    wire [23:0] debug_score;
    wire [9:0] debug_pixel_x;
    wire [9:0] debug_pixel_y;

    integer active_seen = 0;
    integer i;

    always #1 clk = ~clk;

    last_signal_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(btn_left),
        .btn_action(btn_action),
        .btn_right(btn_right),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .debug_frame_tick(debug_frame_tick),
        .debug_state(debug_state),
        .debug_player_lane(debug_player_lane),
        .debug_health(debug_health),
        .debug_prompt_kind(debug_prompt_kind),
        .debug_prompt_slot(debug_prompt_slot),
        .debug_relay_count(debug_relay_count),
        .debug_score(debug_score),
        .debug_pixel_x(debug_pixel_x),
        .debug_pixel_y(debug_pixel_y)
    );

    initial begin
        // Capture ACTION between frame ticks, then let the registered timing
        // pulse deliver it.  This proves the mapper and state are part of the
        // compiled video path without relying on reset-release coincidence.
        repeat (4) @(negedge clk);
        btn_action = 1'b1;
        resetn = 1'b1;
        @(negedge clk);
        btn_action = 1'b0;

        while (!debug_frame_tick) @(negedge clk);
        // Registered frame_tick is consumed by synchronous clients on the
        // following rising edge.
        @(negedge clk);

        if (debug_state != `LS_STATE_PLAY)
            $fatal(1, "ACTION did not enter PLAY through the full core");
        if (debug_player_lane != 1 || debug_health != 3)
            $fatal(1, "unexpected initial gameplay debug state");

        for (i = 0; i < 3000; i = i + 1) begin
            @(negedge clk);
            if ((^rgb === 1'bx) || (de === 1'bx) ||
                (hsync_n === 1'bx) || (vsync_n === 1'bx))
                $fatal(1, "unknown video output at sample %0d", i);
            if (de) begin
                active_seen = active_seen + 1;
                if ((debug_pixel_x >= 640) || (debug_pixel_y >= 480))
                    $fatal(1, "de/debug coordinate misalignment at (%0d,%0d)",
                           debug_pixel_x, debug_pixel_y);
            end else if (rgb != 24'h000000) begin
                $fatal(1, "blanking rgb must be black");
            end
        end

        if (active_seen < 1000)
            $fatal(1, "full renderer did not produce an active stream");
        if ((debug_prompt_kind > `LS_PROMPT_LINK) ||
            (debug_relay_count > 3) || (debug_score === 24'hxxxxxx))
            $fatal(1, "invalid debug contract");

        $display("PASS: full timing + input + state + projector + renderer core compiles and streams");
        $finish;
    end
endmodule
