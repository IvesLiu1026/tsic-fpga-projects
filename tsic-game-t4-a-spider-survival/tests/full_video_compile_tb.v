`timescale 1ns/1ps

// Short production-core smoke.  Exact cadence is covered by video_timing_tb;
// this test ensures state + sprite ROM + renderer elaborate and stream known
// RGB/metadata together without requiring a multi-frame Icarus run.
module full_video_compile_tb;
    reg clk = 0;
    reg resetn = 0;
    reg btn_left = 0;
    reg btn_action = 0;
    reg btn_right = 0;
    wire [23:0] rgb;
    wire de, hsync_n, vsync_n;
    wire [9:0] px, py;
    wire [1:0] game_state;
    wire [2:0] health;
    integer active_seen;
    integer nonblack_seen;
    integer n;

    always #1 clk = ~clk;

    spider_survival_video_core dut (
        .clk(clk),.resetn(resetn),
        .btn_left(btn_left),.btn_action(btn_action),.btn_right(btn_right),
        .rgb(rgb),.de(de),.hsync_n(hsync_n),.vsync_n(vsync_n),
        .debug_pixel_x(px),.debug_pixel_y(py),
        .debug_game_state(game_state),.debug_health(health)
    );

    initial begin
        active_seen = 0;
        nonblack_seen = 0;
        repeat (4) @(posedge clk);
        resetn = 1;
        for (n = 0; n < 7000; n = n + 1) begin
            @(negedge clk);
            if ((^rgb) === 1'bx || de === 1'bx || hsync_n === 1'bx ||
                vsync_n === 1'bx || (^px) === 1'bx || (^py) === 1'bx) begin
                $display("FAIL: unknown video value at cycle %0d",n);
                $fatal(1);
            end
            if (de) begin
                active_seen = active_seen + 1;
                if (rgb != 24'h000000) nonblack_seen = nonblack_seen + 1;
            end
        end
        if (game_state != 0 || health != 3) begin
            $display("FAIL: reset state=%0d health=%0d",game_state,health);
            $fatal(1);
        end
        if (active_seen < 5000 || nonblack_seen < 1000) begin
            $display("FAIL: insufficient stream active=%0d nonblack=%0d",active_seen,nonblack_seen);
            $fatal(1);
        end
        $display("PASS: production video streams active=%0d nonblack=%0d",active_seen,nonblack_seen);
        $finish;
    end
endmodule
