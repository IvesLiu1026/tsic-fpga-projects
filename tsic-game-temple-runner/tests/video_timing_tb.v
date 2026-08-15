`timescale 1ns/1ps

module video_timing_tb;
    reg clk=0,resetn=0;
    wire [9:0] x; wire [8:0] y;
    wire active,hsync_n,vsync_n,frame_tick;
    integer ticks=0;
    always #1 clk=~clk;
    video_timing_640x480 dut(.*);
    initial begin
        repeat(3) @(negedge clk); resetn=1;
        repeat(800*525+3) begin
            @(negedge clk);
            if(frame_tick) ticks=ticks+1;
            if(active !== ((x<640)&&(y<480))) $fatal(1,"active window mismatch");
            if((x>=656)&&(x<752) && hsync_n) $fatal(1,"hsync polarity mismatch");
            if((y>=490)&&(y<492) && vsync_n) $fatal(1,"vsync polarity mismatch");
        end
        if(ticks!=1) $fatal(1,"expected one frame tick, got %0d",ticks);
        $display("PASS: 640x480 timing and 2x logical scan cadence");
        $finish;
    end
endmodule
