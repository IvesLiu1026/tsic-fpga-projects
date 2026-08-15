`timescale 1ns/1ps

// Two-flop synchronizer for an asynchronous active-low board input. The reset
// value is released/high so an input cannot look pressed during reset release.
module ff_sync (
    input  wire clk,
    input  wire resetn,
    input  wire async_in,
    output reg  sync_out
);
    reg meta;

    always @(posedge clk) begin
        if (!resetn) begin
            meta     <= 1'b1;
            sync_out <= 1'b1;
        end else begin
            meta     <= async_in;
            sync_out <= meta;
        end
    end
endmodule
