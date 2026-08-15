`timescale 1ns/1ps

module spawn_pattern_tb;
    reg [3:0] pattern_id;
    wire [2:0] obstacle_mask,coin_mask;
    wire obstacle_kind;
    integer i;
    spawn_pattern dut(.*);

    initial begin
        for(i=0;i<16;i=i+1) begin
            pattern_id=i; #1;
            if (obstacle_mask==3'b111) begin
                $display("FAIL pattern %0d blocks every lane",i); $fatal(1);
            end
            if ((coin_mask & ~obstacle_mask)==0) begin
                $display("FAIL pattern %0d has no safe coin route",i); $fatal(1);
            end
            if (coin_mask==0) begin
                $display("FAIL pattern %0d has no guidance",i); $fatal(1);
            end
        end
        $display("PASS: all 16 spawn patterns preserve a readable route");
        $finish;
    end
endmodule
