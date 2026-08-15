`timescale 1ns/1ps

module video_timing_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    wire [9:0] x;
    wire [9:0] y;
    wire active;
    wire hsync_n;
    wire vsync_n;
    wire frame_tick;

    integer samples = 0;
    integer active_samples = 0;
    integer hsync_low_samples = 0;
    integer vsync_low_samples = 0;
    integer frame_ticks = 0;

    always #1 clk = ~clk;

    video_timing_640x480 dut (
        .clk(clk),
        .resetn(resetn),
        .x(x),
        .y(y),
        .active(active),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick(frame_tick)
    );

    initial begin
        repeat (3) @(negedge clk);
        resetn = 1'b1;

        repeat (800*525) begin
            @(negedge clk);
            samples = samples + 1;
            if (active !== ((x < 640) && (y < 480)))
                $fatal(1, "active mismatch at (%0d,%0d)", x, y);
            if (hsync_n !== ~((x >= 656) && (x < 752)))
                $fatal(1, "hsync mismatch at x=%0d", x);
            if (vsync_n !== ~((y >= 490) && (y < 492)))
                $fatal(1, "vsync mismatch at y=%0d", y);
            if (frame_tick !== ((x == 0) && (y == 0)))
                $fatal(1, "frame tick mismatch at (%0d,%0d)", x, y);
            if (active) active_samples = active_samples + 1;
            if (!hsync_n) hsync_low_samples = hsync_low_samples + 1;
            if (!vsync_n) vsync_low_samples = vsync_low_samples + 1;
            if (frame_tick) frame_ticks = frame_ticks + 1;
        end

        if (samples != 800*525)
            $fatal(1, "sample count mismatch: %0d", samples);
        if (active_samples != 640*480)
            $fatal(1, "active count mismatch: %0d", active_samples);
        if (hsync_low_samples != 96*525)
            $fatal(1, "hsync width/count mismatch: %0d", hsync_low_samples);
        if (vsync_low_samples != 2*800)
            $fatal(1, "vsync width/count mismatch: %0d", vsync_low_samples);
        if (frame_ticks != 1)
            $fatal(1, "expected one frame tick, got %0d", frame_ticks);

        $display("PASS: exact 800x525 timing, sync polarity, and 640x480 active window");
        $finish;
    end
endmodule
