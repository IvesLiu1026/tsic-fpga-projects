`timescale 1ns/1ps

module projection_tb;
    reg clk=0, resetn=0, start=0;
    reg [7:0] depth=0;
    wire busy,done;
    wire [7:0] screen_y,lane_spread;
    wire [3:0] scale;
    always #5 clk=~clk;

    projection_engine dut(.*);

    task check_projection;
        input [7:0] in_depth;
        input [7:0] expected_y;
        input [7:0] expected_spread;
        input [3:0] expected_scale;
        begin
            @(negedge clk); depth=in_depth; start=1;
            @(negedge clk); start=0;
            wait(done); #1;
            if (screen_y!==expected_y || lane_spread!==expected_spread || scale!==expected_scale) begin
                $display("FAIL depth=%0d y=%0d spread=%0d scale=%0d",in_depth,screen_y,lane_spread,scale);
                $fatal(1);
            end
        end
    endtask

    initial begin
        repeat(3) @(negedge clk); resetn=1;
        check_projection(8'd0,   8'd70,  8'd8,   4'd1);
        check_projection(8'd128, 8'd110, 8'd72,  4'd5);
        check_projection(8'd230, 8'd198, 8'd123, 4'd8);
        check_projection(8'd255, 8'd228, 8'd135, 4'd8);
        $display("PASS: projection_engine quadratic depth mapping");
        $finish;
    end
endmodule
