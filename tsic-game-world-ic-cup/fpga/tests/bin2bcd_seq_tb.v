`timescale 1ns/1ps

module bin2bcd_seq_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg start = 1'b0;
    reg [19:0] binary = 20'd0;
    wire [23:0] bcd;
    wire busy;
    wire done;
    always #5 clk = ~clk;

    bin2bcd_seq #(
        .BIN_BITS(20),
        .DIGITS(6),
        .COUNT_BITS(5)
    ) dut (
        .clk(clk), .resetn(resetn), .start(start), .binary(binary),
        .bcd(bcd), .busy(busy), .done(done)
    );

    task convert_and_expect;
        input [19:0] value;
        input [23:0] expected;
        begin
            @(negedge clk); binary = value; start = 1'b1;
            @(negedge clk); start = 1'b0;
            wait(done);
            #1;
            if (bcd !== expected)
                $fatal(1, "%0d converted to %h, expected %h",
                       value, bcd, expected);
            @(negedge clk);
        end
    endtask

    initial begin
        repeat (2) @(posedge clk);
        @(negedge clk); resetn = 1'b1;
        convert_and_expect(20'd0,      24'h000000);
        convert_and_expect(20'd9,      24'h000009);
        convert_and_expect(20'd10,     24'h000010);
        convert_and_expect(20'd123456, 24'h123456);
        convert_and_expect(20'd999999, 24'h999999);
        $display("PASS: sequential binary-to-BCD conversion");
        $finish;
    end
endmodule
