`timescale 1ns/1ps

module debounce3_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg [2:0] pin_n = 3'b111;
    wire [2:0] pressed;

    always #5 clk = ~clk;

    debounce3 #(
        .SAMPLE_COUNT(2),
        .COUNT_BITS(2)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .pin_n(pin_n),
        .pressed(pressed)
    );

    task wait_samples;
        input integer count;
        integer i;
        begin
            for (i = 0; i < count * 2; i = i + 1)
                @(posedge clk);
            #1;
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        resetn = 1'b1;

        // A short bounce must not become a press.
        pin_n[0] = 1'b0;
        wait_samples(2);
        pin_n[0] = 1'b1;
        wait_samples(4);
        if (pressed[0] !== 1'b0) begin
            $display("FAIL: short bounce became a press");
            $fatal;
        end

        // Four stable samples assert exactly the intended channel.
        pin_n[1] = 1'b0;
        wait_samples(4);
        if (pressed !== 3'b010) begin
            $display("FAIL: stable press mismatch pressed=%b", pressed);
            $fatal;
        end

        // Four released samples clear it; the other channels remain clear.
        pin_n[1] = 1'b1;
        wait_samples(4);
        if (pressed !== 3'b000) begin
            $display("FAIL: stable release mismatch pressed=%b", pressed);
            $fatal;
        end

        // Simultaneous inputs are independently debounced.
        pin_n = 3'b010;
        wait_samples(4);
        if (pressed !== 3'b101) begin
            $display("FAIL: simultaneous press mismatch pressed=%b", pressed);
            $fatal;
        end

        $display("PASS: debounce3 stable-sample contract");
        $finish;
    end
endmodule
