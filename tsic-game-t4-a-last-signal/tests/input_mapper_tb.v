`timescale 1ns/1ps

module input_mapper_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg left_level = 0;
    reg action_level = 0;
    reg right_level = 0;
    wire left_press;
    wire action_press;
    wire right_press;

    always #5 clk = ~clk;

    last_signal_input_mapper dut (.*);

    task capture_level;
        input [2:0] levels;
        begin
            @(negedge clk);
            {right_level, action_level, left_level} = levels;
            @(posedge clk);
            @(negedge clk);
            {right_level, action_level, left_level} = 3'b000;
            @(posedge clk);
        end
    endtask

    task expect_frame;
        input [2:0] expected;
        begin
            @(negedge clk);
            frame_tick = 1'b1;
            #1;
            if ({right_press, action_press, left_press} !== expected)
                $fatal(1, "frame event got %b expected %b",
                       {right_press, action_press, left_press}, expected);
            @(posedge clk);
            #1;
            if ({right_press, action_press, left_press} !== 3'b000)
                $fatal(1, "mapper pulse lasted beyond one sampling edge");
            @(negedge clk);
            frame_tick = 1'b0;
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        resetn = 1'b1;

        capture_level(3'b001);
        expect_frame(3'b001);
        expect_frame(3'b000);

        capture_level(3'b010);
        expect_frame(3'b010);

        // Two direction edges captured anywhere in one game frame cancel.
        capture_level(3'b001);
        capture_level(3'b100);
        expect_frame(3'b000);

        // A direction conflict never suppresses the independent ACTION event.
        capture_level(3'b111);
        expect_frame(3'b010);

        // A held button emits once and must be released before re-arming.
        @(negedge clk); action_level = 1'b1;
        @(posedge clk);
        expect_frame(3'b010);
        expect_frame(3'b000);
        @(negedge clk); action_level = 1'b0;
        @(posedge clk);

        // A rise coincident with frame_tick is included in that frame.
        @(negedge clk);
        right_level = 1'b1;
        frame_tick = 1'b1;
        #1;
        if ({right_press, action_press, left_press} !== 3'b100)
            $fatal(1, "coincident frame edge was lost");
        @(posedge clk);
        @(negedge clk);
        frame_tick = 1'b0;
        right_level = 1'b0;

        $display("PASS: frame-safe three-button mapper and LEFT+RIGHT neutral");
        $finish;
    end
endmodule
