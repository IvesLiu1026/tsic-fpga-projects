`timescale 1ns/1ps

module video_timing_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire de;
    wire hsync_n;
    wire vsync_n;
    wire frame_tick;
    integer cycles;
    integer active_count;
    integer hsync_low_count;
    integer vsync_low_count;
    integer tick_count;

    always #1 clk = ~clk;

    bit_nut_video_timing_640x480 dut (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick(frame_tick)
    );

    initial begin
        repeat (3) @(negedge clk);
        resetn = 1'b1;
        active_count = 0;
        hsync_low_count = 0;
        vsync_low_count = 0;
        tick_count = 0;
        for (cycles = 0; cycles < 800*525; cycles = cycles + 1) begin
            @(posedge clk);
            #1;
            if (de) active_count = active_count + 1;
            if (!hsync_n) hsync_low_count = hsync_low_count + 1;
            if (!vsync_n) vsync_low_count = vsync_low_count + 1;
            if (frame_tick) tick_count = tick_count + 1;
        end
        if (active_count != 640*480)
            $fatal(1, "active pixels=%0d expected %0d",
                   active_count, 640*480);
        if (hsync_low_count != 96*525)
            $fatal(1, "HSYNC low=%0d expected %0d",
                   hsync_low_count, 96*525);
        if (vsync_low_count != 2*800)
            $fatal(1, "VSYNC low=%0d expected %0d",
                   vsync_low_count, 2*800);
        if (tick_count != 1)
            $fatal(1, "frame_tick count=%0d expected 1", tick_count);
        if (pixel_x != 0 || pixel_y != 0)
            $fatal(1, "counter did not wrap to origin: %0d,%0d",
                   pixel_x, pixel_y);
        $display("PASS: 640x480 timing, sync widths and one 60 Hz tick");
        $finish;
    end
endmodule
