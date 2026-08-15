`timescale 1ns/1ps

module video_timing_tb;
    reg clk = 0;
    reg resetn = 0;
    wire [9:0] x;
    wire [9:0] y;
    wire active, hsync_n, vsync_n, frame_tick;
    integer cycles;
    integer active_count;
    integer hsync_low_count;
    integer vsync_low_count;
    reg [9:0] start_x;
    reg [9:0] start_y;

    always #5 clk = ~clk;

    coinfall_video_timing_640x480 dut (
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
        repeat (3) @(posedge clk);
        resetn = 1;
        wait (frame_tick);
        #1;
        start_x = x;
        start_y = y;

        active_count = 0;
        hsync_low_count = 0;
        vsync_low_count = 0;
        for (cycles = 0; cycles < 420000; cycles = cycles + 1) begin
            if (active) active_count = active_count + 1;
            if (!hsync_n) hsync_low_count = hsync_low_count + 1;
            if (!vsync_n) vsync_low_count = vsync_low_count + 1;
            @(posedge clk);
            #1;
        end

        if (x !== start_x || y !== start_y)
            $fatal(1, "frame ended at x=%0d y=%0d, start x=%0d y=%0d",
                   x, y, start_x, start_y);
        if (active_count != 307200)
            $fatal(1, "active pixels=%0d", active_count);
        if (hsync_low_count != 50400)
            $fatal(1, "hsync low clocks=%0d", hsync_low_count);
        if (vsync_low_count != 1600)
            $fatal(1, "vsync low clocks=%0d", vsync_low_count);
        $display("PASS: exact 800x525 VGA timing");
        $finish;
    end
endmodule
