`timescale 1ns/1ps

module spider_bcd4_tb;
    reg clk = 0;
    reg resetn = 0;
    reg start = 0;
    reg [15:0] score_value = 0;
    reg [15:0] time_value = 0;
    reg [15:0] combo_value = 0;
    reg [15:0] obstacle_value = 0;
    wire [19:0] score_digits;
    wire [19:0] time_digits;
    wire [19:0] combo_digits;
    wire [19:0] obstacle_digits;

    always #1 clk = ~clk;

    spider_bcd4 dut (.*);

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        resetn = 1;
        score_value = 16'd340;
        time_value = 16'd53;
        combo_value = 16'd7;
        obstacle_value = 16'd12;
        start = 1;
        @(negedge clk);
        start = 0;

        // Inputs change immediately after start; all four results must still
        // belong to the same captured frame snapshot.
        score_value = 16'd9999;
        time_value = 16'd99;
        combo_value = 16'd63;
        obstacle_value = 16'd255;
        repeat (70) @(posedge clk);

        if (score_digits !== 20'h00340 || time_digits !== 20'h00053 ||
            combo_digits !== 20'h00007 || obstacle_digits !== 20'h00012)
            $fatal(1, "BCD snapshot mismatch S=%h T=%h C=%h O=%h",
                   score_digits,time_digits,combo_digits,obstacle_digits);
        $display("PASS: shared BCD datapath captures one atomic four-value snapshot");
        $finish;
    end
endmodule
