`timescale 1ns / 1ps

module frame_debounce5_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg [4:0] raw_pressed = 0;
    wire [4:0] pressed;

    frame_debounce5 dut (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .raw_pressed(raw_pressed), .pressed(pressed)
    );

    always #5 clk = ~clk;

    task sample;
        begin
            @(negedge clk); frame_tick = 1;
            @(negedge clk); frame_tick = 0;
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        resetn = 1;

        raw_pressed = 5'b00101;
        sample();
        if (pressed != 0) $fatal(1, "debounce accepted first sample");
        sample();
        if (pressed != 5'b00101) $fatal(1, "debounce missed stable press");

        raw_pressed = 5'b00100;
        sample();
        raw_pressed = 5'b00101;
        sample();
        if (pressed != 5'b00101) $fatal(1, "single-frame bounce changed output");

        raw_pressed = 0;
        sample();
        if (pressed != 5'b00101) $fatal(1, "debounce released too early");
        sample();
        if (pressed != 0) $fatal(1, "debounce missed stable release");

        $display("ALL FRAME DEBOUNCE TESTS PASSED");
        $finish;
    end
endmodule
