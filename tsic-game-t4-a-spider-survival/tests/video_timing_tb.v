`timescale 1ns/1ps

module video_timing_tb;
    reg clk = 0;
    reg resetn = 0;
    wire [9:0] pixel_x, pixel_y;
    wire active, hsync_n, vsync_n, frame_tick;
    integer clocks;
    integer active_count;
    integer hsync_low_count;
    integer vsync_low_count;
    integer tick_count;

    always #1 clk = ~clk;

    video_timing_640x480 dut (
        .clk(clk),.resetn(resetn),.pixel_x(pixel_x),.pixel_y(pixel_y),
        .active(active),.hsync_n(hsync_n),.vsync_n(vsync_n),
        .frame_tick(frame_tick)
    );

    initial begin
        repeat (4) @(posedge clk);
        resetn = 1;
        clocks = 0;
        active_count = 0;
        hsync_low_count = 0;
        vsync_low_count = 0;
        tick_count = 0;

        // Count one complete raster beginning at coordinate 0,0.
        while (clocks < 420000) begin
            @(negedge clk);
            clocks = clocks + 1;
            if (active) active_count = active_count + 1;
            if (!hsync_n) hsync_low_count = hsync_low_count + 1;
            if (!vsync_n) vsync_low_count = vsync_low_count + 1;
            if (frame_tick) tick_count = tick_count + 1;
        end

        if (pixel_x !== 799 || pixel_y !== 524 || frame_tick !== 1'b1) begin
            $display("FAIL: final raster coordinate: %0d,%0d",pixel_x,pixel_y);
            $fatal(1);
        end
        if (active_count != 307200) begin
            $display("FAIL: active=%0d",active_count);
            $fatal(1);
        end
        if (hsync_low_count != 50400) begin
            $display("FAIL: hsync-low=%0d",hsync_low_count);
            $fatal(1);
        end
        if (vsync_low_count != 1600) begin
            $display("FAIL: vsync-low=%0d",vsync_low_count);
            $fatal(1);
        end
        @(posedge clk);
        @(negedge clk);
        if (pixel_x !== 0 || pixel_y !== 0 || frame_tick !== 1'b0) begin
            $display("FAIL: wrap/tick x=%0d y=%0d tick=%b",pixel_x,pixel_y,frame_tick);
            $fatal(1);
        end
        if (tick_count != 1) begin
            $display("FAIL: frame tick count=%0d",tick_count);
            $fatal(1);
        end
        $display("PASS: exact 800x525 timing active=%0d hsync-low=%0d vsync-low=%0d",
                 active_count,hsync_low_count,vsync_low_count);
        $finish;
    end
endmodule
