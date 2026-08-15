`timescale 1ns/1ps

module debounce5_tb;
    reg clk=0, resetn=0;
    reg [4:0] pin_n=5'b11111;
    wire [4:0] pressed;
    always #1 clk=~clk;
    debounce5 #(.SAMPLE_COUNT(2),.COUNT_BITS(2)) dut(.*);

    initial begin
        repeat(3) @(negedge clk); resetn=1;
        pin_n[2]=0;
        repeat(6) @(negedge clk);
        if(pressed[2]) $fatal(1,"debounce accepted fewer than four samples");
        repeat(3) @(negedge clk);
        if(pressed!==5'b00100) $fatal(1,"BTN3 did not debounce pressed");
        pin_n[2]=1; pin_n[4]=0;
        repeat(8) @(negedge clk);
        if(pressed!==5'b10000) $fatal(1,"release/second-button debounce failed");
        $display("PASS: five buttons share a four-sample debounce timebase");
        $finish;
    end
endmodule
