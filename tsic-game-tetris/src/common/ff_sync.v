`timescale 1ns / 1ps

module ff_sync (
    input  wire clk,
    input  wire resetn,
    input  wire in,
    output reg  out
);
    reg meta;
    always @(posedge clk) begin
        if (!resetn) begin
            meta <= 1'b1;
            out  <= 1'b1;
        end else begin
            meta <= in;
            out  <= meta;
        end
    end
endmodule
