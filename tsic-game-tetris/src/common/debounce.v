`timescale 1ns / 1ps

// Board buttons are active-low; output is an active-high, stable level.
module debounce #(
    parameter integer DEBOUNCE_CYCLES = 100000,
    parameter integer CNT_BITS = 17
) (
    input  wire clk,
    input  wire resetn,
    input  wire in,
    output reg  out
);
    reg [CNT_BITS-1:0] count;
    wire pressed = ~in;

    always @(posedge clk) begin
        if (!resetn) begin
            count <= {CNT_BITS{1'b0}};
            out   <= 1'b0;
        end else if (pressed == out) begin
            count <= {CNT_BITS{1'b0}};
        end else if (count == DEBOUNCE_CYCLES-1) begin
            count <= {CNT_BITS{1'b0}};
            out   <= pressed;
        end else begin
            count <= count + 1'b1;
        end
    end
endmodule
